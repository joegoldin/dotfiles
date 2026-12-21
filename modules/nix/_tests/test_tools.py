#!/usr/bin/env python3
"""Exercise Justfile wiring without updating packages or touching the real store."""

import base64
import json
import os
from pathlib import Path
import re
import select
import shutil
import subprocess
import sys
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[3]
JUST = shutil.which("just")


class ToolRecipes(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.work = Path(self.tmp.name)
        shutil.copy(ROOT / "Justfile", self.work / "Justfile")
        (self.work / "modules/nix").mkdir(parents=True)
        shutil.copy(ROOT / "modules/nix/_update-packages.py", self.work / "modules/nix/_real-update-packages.py")
        shutil.copy(ROOT / "modules/nix/_review-closure-findings.py", self.work / "modules/nix")
        shutil.copy(ROOT / "modules/nix/_recipe-status.sh", self.work / "modules/nix")
        shutil.copy(ROOT / "modules/nix/_build-host.sh", self.work / "modules/nix")
        (self.work / "modules/nix/_update-packages.py").write_text(
            'import os, runpy, sys\n'
            'if sys.argv[1] == "user":\n'
            '    with open(os.environ["CALL_LOG"], "a") as log:\n'
            '        print("update-user-tools", file=log)\n'
            'else:\n'
            '    runpy.run_path("modules/nix/_real-update-packages.py", run_name="__main__")\n'
        )
        (self.work / "modules/nix/_with-github-auth.sh").write_text('exec "$@"\n')
        (self.work / "modules/nix/_update-flake-hashes.py").write_text(
            'import os\n'
            'with open(os.environ["CALL_LOG"], "a") as log:\n'
            '    print("refresh-hashes", file=log)\n'
            'raise SystemExit(int(os.environ.get("HASH_RC", "0")))\n'
        )
        self.log = self.work / "calls"
        self.bin = self.work / "bin"
        self.bin.mkdir()
        self.env = os.environ | {
            "PATH": f"{self.bin}:{os.environ['PATH']}",
            "CALL_LOG": str(self.log),
            "TARGETS": '{"example":{"args":[],"hook":null},"broken":{"args":[],"hook":null}}',
        }
        for name in ("nix", "nix-fast-build", "nix-update", "sudo", "nh", "sbomnix", "grype"):
            script = self.bin / name
            script.write_text(
                "#!/usr/bin/env bash\n"
                'printf "%s\\n" "$(basename "$0") $*" >> "$CALL_LOG"\n'
                'case "$(basename "$0")" in\n'
                '  nix) case ${DOTFILES_DOMAIN_KEY:-} in sshUser) echo tester; exit;; rennalaSshDomain) echo moon.test; exit;; esac; '
                'if [[ "$*" == *"flake check"* ]]; then exit "${VALIDATE_RC:-0}"; fi; '
                'if [[ "$*" == *"flake prefetch"* ]]; then echo \'{"storePath":"/nix/store/snapshot"}\'; fi; '
                'if [[ "$*" == *"nixpkgs#grype"* ]]; then '
                'while [[ "$1" != --command ]]; do shift; done; shift; exec "$@"; fi; '
                'if [[ "$*" == *builtins.currentSystem* ]]; then echo x86_64-linux; elif [[ "$*" == *".#packages."* ]]; then echo "$TARGETS"; fi ;;\n'
                '  nix-fast-build) exit "${BUILD_RC:-0}" ;;\n'
                '  nix-update) [[ "$*" != *broken* ]] || exit 1 ;;\n'
                '  nh) [[ "${BUILD_RC:-0}" == 0 ]] || exit "$BUILD_RC"; '
                'if [[ "$*" != *--out-link* ]]; then exit 0; fi; '
                'while [[ "$1" != --out-link ]]; do shift; done; '
                'ln -s /nix/store/test-system "$2" ;;\n'
                '  sbomnix) exit "${SBOM_RC:-0}" ;;\n'
                '  grype) for arg in "$@"; do\n'
                '    if [[ "$arg" == json=* && -n "${AUDIT_REPORT:-}" ]]; then\n'
                '      printf "%s" "$AUDIT_REPORT" > "${arg#json=}"; fi; done;\n'
                '    exit "${AUDIT_RC:-0}" ;;\n'
                "esac\n"
            )
            script.chmod(0o755)

    def run_recipe(self, *args, **env):
        return subprocess.run(
            [JUST, *args], cwd=self.work, env=self.env | env,
            text=True, capture_output=True,
        )

    def calls(self):
        return self.log.read_text().splitlines() if self.log.exists() else []

    def terminal_recipe(self, *args, **env):
        master, slave = os.openpty()
        self.addCleanup(os.close, master)
        with os.fdopen(slave, "wb") as tty:
            result = subprocess.run(
                [JUST, *args], cwd=self.work, stdout=subprocess.PIPE, stderr=tty,
                env=self.env | {"TERM": "xterm-256color", "DOTFILES_JUST_PARENT": ""} | env,
                timeout=15,
            )
            # Darwin discards unread PTY output when the last slave closes.
            data = bytearray()
            while select.select([master], [], [], 0)[0]:
                data.extend(os.read(master, 4096))
        self.assertNotIn(b"\033]7501;", result.stdout)
        reports = []
        for body in re.findall(rb"\x1b\]7501;([^\x1b]+)\x1b\\", data):
            fields = dict(pair.split("=", 1) for pair in body.decode().split(":"))
            self.assertEqual(fields["app"], "just")
            self.assertNotIn("progress", fields)
            reports.append((fields["state"], base64.b64decode(fields["title"]).decode()))
        return result.returncode, reports

    def test_build_on_preserves_target_and_flags(self):
        for recipe, args, target, expected in [
            ("malenia", ["192.168.8.200", "--boot-only", "--keep-going"], "tester@192.168.8.200", "--keep-going"),
            ("scarab", ["pi.test", "alice"], "alice@pi.test", "--fallback"),
            ("melina", ["home.test", "222"], "tester@home.test", "--elevation-strategy passwordless"),
            ("erdtree-skip-cache", [], "tester@erdtree", "--option substituters https://cache.nixos.org"),
        ]:
            with self.subTest(recipe=recipe):
                result = self.run_recipe("build-to-" + recipe, *args, "--build-on", "bob@builder")
                self.assertEqual(result.returncode, 0, result.stderr)
                call = self.calls()[-1]
                self.assertIn(f"--target-host {target} --build-host bob@builder", call)
                self.assertIn(expected, call)
                self.assertIn("nh os boot" if recipe == "malenia" else "nh os switch", call)

    def test_cloud_builder_defaults_and_override(self):
        for args in [[], ["--build-on", "elphael"]]:
            result = self.run_recipe("build-to-all", *args)
            self.assertEqual(result.returncode, 0, result.stderr)
            calls = [c for c in self.calls() if c.startswith("nh ")][-5:]
            self.assertEqual(len(calls), 5)
            for call, host in zip(calls, ["erdtree", "siofra", "moon.test", "dectus", "farum-azula"]):
                builder = "elphael" if args else host
                self.assertIn(f"--target-host tester@{host} --build-host tester@{builder}", call)
            self.assertIn("--fallback", calls[2])

    def test_builder_shortcuts_and_defaults(self):
        for args, builder in [
            (["build-to-malenia"], "tester@erdtree"),
            (["build-to-malenia", "deck.test", "--deck"], "tester@deck.test"),
            (["build-to-malenia", "--local"], None),
            (["build-to-erdtree", "--local"], None),
            (["build-to-scarab"], None),
            (["build-to-melina"], None),
            (["build-to-erdtree-skip-cache"], None),
        ]:
            with self.subTest(args=args):
                result = self.run_recipe(*args)
                self.assertEqual(result.returncode, 0, result.stderr)
                call = self.calls()[-1]
                self.assertIn("nh os switch", call)
                if builder:
                    self.assertIn(f"--build-host {builder}", call)
                else:
                    self.assertNotIn("--build-host", call)

    def test_cloud_build_failure_stops_sequence(self):
        result = self.run_recipe("build-to-all", "--build-on", "elphael", BUILD_RC="17")
        self.assertEqual(result.returncode, 17, result.stderr)
        self.assertEqual(len([c for c in self.calls() if c.startswith("nh ")]), 1)
        self.assertNotIn("Switched", result.stdout)

    def test_builder_selection_conflicts(self):
        for args in [("build-to-erdtree", "--local"), ("build-to-malenia", "--deck"), ("build-to-malenia", "--local")]:
            result = self.run_recipe(*args, "--build-on", "elphael")
            self.assertNotEqual(result.returncode, 0)
        self.assertFalse(any(c.startswith("nh ") for c in self.calls()))

    def test_local_build_on_forwards_other_nh_args(self):
        result = self.run_recipe("build", "--build-on", "elphael", "--keep-going")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertTrue(any("--build-host tester@elphael --keep-going" in c for c in self.calls()))

    def test_build_reports_outcome_without_arguments(self):
        for code, state in [(0, "done"), (17, "error"), (130, "idle")]:
            with self.subTest(code=code):
                rc, reports = self.terminal_recipe("build", "--out-link", "private-link", BUILD_RC=str(code))
                self.assertEqual(rc, code)
                self.assertEqual(reports, [("working", "just build"), (state, "just build")])

    def test_nested_recipe_restores_parent_until_it_finishes(self):
        rc, reports = self.terminal_recipe("flake-update", HASH_RC="1")
        self.assertEqual(rc, 1)
        self.assertEqual(reports, [
            ("working", "just flake-update"), ("working", "just update-flake-hashes"),
            ("working", "just flake-update"), ("error", "just flake-update"),
        ])

    def test_redirected_output_has_no_terminal_metadata(self):
        result = self.run_recipe("build", "--out-link", "result")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertNotIn("\033]7501;", result.stdout + result.stderr)

    def test_check_validates_before_parallel_build(self):
        result = self.run_recipe("check")
        self.assertEqual(result.returncode, 0, result.stderr)
        calls = self.calls()
        self.assertEqual(len(calls), 3, calls)
        self.assertIn("flake check --no-build", calls[1])
        self.assertIn("--show-trace", calls[1])
        self.assertTrue(calls[2].startswith("nix-fast-build --flake .#checks."))
        self.assertIn("--impure --eval-workers 2 --max-jobs 2", calls[2])

    def test_validation_failure_stops_build(self):
        result = self.run_recipe("check", VALIDATE_RC="1")
        self.assertNotEqual(result.returncode, 0)
        self.assertFalse(any(c.startswith("nix-fast-build") for c in self.calls()))
        self.assertNotIn("Check completed!", result.stdout)

    def test_build_failure_is_not_success(self):
        result = self.run_recipe("check", BUILD_RC="1")
        self.assertNotEqual(result.returncode, 0)
        self.assertNotIn("Check completed!", result.stdout)

    def test_fast_build_forwards_target_and_flags(self):
        result = self.run_recipe("fast-build", "packages", "--no-link")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("--flake .#packages.", self.calls()[0])
        self.assertTrue(self.calls()[0].endswith("--no-link"))

    def test_update_uses_installed_tool(self):
        result = self.run_recipe("update-pkgs", "example")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual([c for c in self.calls() if c.startswith("nix-update ")], ["nix-update --flake example"])

    def test_update_failure_continues_but_fails_recipe(self):
        result = self.run_recipe("update-pkgs", "broken", "example")
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual([c for c in self.calls() if c.startswith("nix-update ")], ["nix-update --flake broken", "nix-update --flake example"])

    def test_update_discovers_new_output(self):
        result = self.run_recipe("update-pkgs", TARGETS='{"new-package":{"args":[],"hook":null}}')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("nix-update --flake new-package", self.calls())

    def test_flake_update_refreshes_hashes_before_reporting_success(self):
        result = self.run_recipe("flake-update", HASH_RC="1")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("flake update", self.calls()[0])
        self.assertEqual(self.calls()[1:], ["refresh-hashes"])
        self.assertNotIn("Flake updated!", result.stdout)

    def test_update_all_audits_the_build_output_at_high_severity(self):
        result = self.run_recipe("update-all", TARGETS='{}')
        self.assertEqual(result.returncode, 0, result.stderr)
        if sys.platform.startswith("linux"):
            self.assertEqual(self.calls()[-1], "update-user-tools")
        build, sbom, audit = [
            call for call in self.calls() if call.startswith(("nh ", "sbomnix ", "grype "))
        ]
        self.assertIn(" build ", build)
        self.assertIn(" --out-link ", build)
        self.assertTrue(sbom.endswith(" /nix/store/test-system"), sbom)
        self.assertIn("/closure.cdx.json --fail-on high -o table -o json=", audit)

    def test_audit_failure_stops_update_all(self):
        result = self.run_recipe("update-all", AUDIT_RC="2", TARGETS='{}')
        self.assertNotEqual(result.returncode, 0)
        self.assertTrue(self.calls()[-1].startswith("grype "), self.calls())
        self.assertNotIn("Update sweep complete", result.stdout)
        self.assertNotIn("Update sweep built and audited", result.stdout)
        self.assertIn("`_update-build-audit` failed", result.stderr)

    def audit_findings(self, *matches, status="2"):
        return self.run_recipe(
            "audit-closure", "/nix/store/test-system", AUDIT_RC=status,
            AUDIT_REPORT=json.dumps({"matches": matches}),
        )

    def reviewed_finding(self, **artifact):
        return {
            "vulnerability": {"id": "CVE-2026-84243", "severity": "High"},
            "artifact": {
                "id": "/nix/store/cdmb7ba2vi4w76rf0icdikw9mkcd66ih-glibc-2.44-79.drv",
                "name": "glibc", "type": "nix", "version": "2.44-79", **artifact,
            },
        }

    def test_reviewed_finding_on_exact_build_does_not_block(self):
        result = self.audit_findings(self.reviewed_finding())
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("Reviewed exception: CVE-2026-84243", result.stdout)

    def test_same_cve_on_different_build_still_blocks(self):
        result = self.audit_findings(self.reviewed_finding(id="different-glibc-2.44-79.drv"))
        self.assertNotEqual(result.returncode, 0)

    def test_unreviewed_cve_on_reviewed_build_still_blocks(self):
        new = self.reviewed_finding()
        new["vulnerability"]["id"] = "CVE-2026-0000"
        result = self.audit_findings(self.reviewed_finding(), new)
        self.assertNotEqual(result.returncode, 0)

    def test_scanner_error_cannot_be_accepted_as_reviewed(self):
        result = self.audit_findings(self.reviewed_finding(), status="1")
        self.assertNotEqual(result.returncode, 0)
        self.assertNotIn("Reviewed exception", result.stdout)

    def test_sbom_failure_does_not_scan(self):
        result = self.run_recipe("_update-build-audit", SBOM_RC="1")
        self.assertNotEqual(result.returncode, 0)
        self.assertTrue(self.calls()[-1].startswith("sbomnix "), self.calls())

    def test_build_failure_does_not_scan(self):
        result = self.run_recipe("_update-build-audit", BUILD_RC="1")
        self.assertNotEqual(result.returncode, 0)
        self.assertTrue(self.calls()[-1].startswith("nh "), self.calls())

    def test_gc_defaults_to_preview_without_pruning_generations(self):
        result = self.run_recipe("nix-gc-fast")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.calls(), ["sudo fast-nix-gc --dry-run --no-vacuum"])

    def test_gc_collection_requires_explicit_mode(self):
        result = self.run_recipe("nix-gc-fast", "collect")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.calls(), ["sudo fast-nix-gc --no-vacuum"])

    def test_invalid_gc_mode_does_not_touch_store(self):
        result = self.run_recipe("nix-gc-fast", "typo")
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(self.calls(), [])


if __name__ == "__main__":
    unittest.main()
