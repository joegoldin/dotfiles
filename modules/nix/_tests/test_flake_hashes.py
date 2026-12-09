#!/usr/bin/env python3
"""Check refresh behavior when a locked source changes a Cargo vendor tree."""

import importlib.util
import json
from pathlib import Path
from subprocess import CompletedProcess
import tempfile
import unittest
from unittest.mock import patch


spec = importlib.util.spec_from_file_location(
    "flake_hashes", Path(__file__).resolve().parents[1] / "_update-flake-hashes.py",
)
assert spec is not None and spec.loader is not None
updater = importlib.util.module_from_spec(spec)
spec.loader.exec_module(updater)


def source(name):
    return f"git+https://example.com/{name}#" + "a" * 40


class PunktfunkHashes(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.src = Path(tmp.name)
        (self.src / "packaging/nix").mkdir(parents=True)
        self.hashes = self.src / "git-hashes.json"
        self.hashes.write_text(json.dumps({source("stale"): "old", source("kept"): "cached"}))
        (self.src / "Cargo.lock").write_text("\n".join(
            f'[[package]]\nsource = "{entry}"\n'
            for entry in (source("new%2Drepo"), source("new%2Drepo"), source("upstream"), source("kept"))
        ))
        (self.src / "packaging/nix/packages.nix").write_text(
            f'outputHashes = {{\n  "{source("upstream")}" = "sha256-aaaa=";\n}};\n'
        )

    def test_fetches_only_missing_hashes_and_prunes_stale_ones(self):
        with patch.object(updater, "prefetch", return_value="new-hash") as prefetch:
            updater.refresh(self.src, self.hashes)
            updater.refresh(self.src, self.hashes)
        prefetch.assert_called_once_with(source("new-repo"))
        self.assertEqual(json.loads(self.hashes.read_text()), {
            source("kept"): "cached", source("new-repo"): "new-hash",
        })

    def test_fetch_failure_leaves_existing_pins_intact(self):
        original = self.hashes.read_bytes()
        with patch.object(updater, "prefetch", side_effect=ValueError("fetch failed")):
            with self.assertRaisesRegex(ValueError, "fetch failed"):
                updater.refresh(self.src, self.hashes)
        self.assertEqual(self.hashes.read_bytes(), original)

    def test_prefetch_uses_full_locked_revision_and_crane_fetch_flags(self):
        with patch.object(updater, "nix", return_value='{"hash":"test"}') as nix:
            self.assertEqual(updater.prefetch(source("repo").replace("#", "?rev=aaaa#")), "test")
        self.assertEqual(nix.call_args.args[-6:], (
            "--fetch-submodules", "--fetch-lfs", "--url", "https://example.com/repo", "--rev", "a" * 40,
        ))


class GramHash(unittest.TestCase):
    def test_refreshes_once_per_revision(self):
        with tempfile.TemporaryDirectory() as directory:
            pin = Path(directory) / "vendor-hash.json"
            pin.write_text('{"rev":"old","hash":"old-hash"}')
            with patch.object(updater, "gram_vendor_hash", return_value="new-hash") as prefetch:
                updater.refresh_gram("new", pin)
                updater.refresh_gram("new", pin)
            prefetch.assert_called_once_with()
            self.assertEqual(json.loads(pin.read_text()), {"rev": "new", "hash": "new-hash"})

    def test_gets_hash_from_gram_vendor_mismatch(self):
        result = CompletedProcess([], 1, stderr=(
            "error: hash mismatch in fixed-output derivation '/nix/store/id-gram-3.7.0-vendor-staging.drv':\n"
            "         specified: sha256-old=\n"
            "            got:    sha256-new=\n"
        ))
        with patch.object(updater.subprocess, "run", return_value=result):
            self.assertEqual(updater.gram_vendor_hash(), "sha256-new=")

    def test_rejects_mismatch_from_a_different_derivation(self):
        result = CompletedProcess([], 1, stderr=(
            "error: hash mismatch in fixed-output derivation '/nix/store/id-unrelated.drv':\n"
            "         specified: sha256-old=\n"
            "            got:    sha256-unrelated=\n"
        ))
        with patch.object(updater.subprocess, "run", return_value=result), patch("sys.stderr"):
            with self.assertRaisesRegex(ValueError, "Gram's vendor hash"):
                updater.gram_vendor_hash()


if __name__ == "__main__":
    unittest.main()
