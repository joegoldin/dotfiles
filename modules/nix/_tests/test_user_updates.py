#!/usr/bin/env python3
"""Exercise inventory discovery without modifying any installed tool."""

import importlib.util
import json
import os
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location(
    "updates", Path(__file__).resolve().parents[1] / "_update-packages.py"
)
updates = importlib.util.module_from_spec(spec)
spec.loader.exec_module(updates)


class UserUpdates(unittest.TestCase):
    def setUp(self):
        tmp = TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name) / "home"
        self.home.mkdir()
        self.enterContext(
            patch.dict(os.environ, {"HOME": str(self.home), "PATH": ""}, clear=True)
        )

    def test_two_new_uv_tools_use_one_manager_update(self):
        for name in ["new-cli", "other-cli"]:
            binary = self.home / ".local/share/uv/tools" / name / "bin" / name
            binary.parent.mkdir(parents=True)
            binary.write_text("")
            binary.chmod(0o755)
            dest = self.home / ".local/bin" / name
            dest.parent.mkdir(exist_ok=True, parents=True)
            dest.symlink_to(binary)
        plan = list(updates.user_plan())
        self.assertEqual(len(plan), 1)
        self.assertEqual(plan[0][-4:], ["uv", "tool", "upgrade", "--all"])

    def test_copied_executable_blocks_sweep(self):
        path = self.home / ".local/bin/new-cli"
        path.parent.mkdir(parents=True)
        path.write_text("")
        path.chmod(0o755)
        with self.assertRaisesRegex(ValueError, "no update owner"):
            list(updates.user_plan())

    def test_store_owned_gh_extensions_not_mutated(self):
        base = self.home / ".local/share/gh/extensions"
        base.mkdir(parents=True)
        external = self.home.parent / "outside-home"
        external.mkdir()
        (base / "gh-owned-by-nix").symlink_to(external)
        (base / "gh-personal").mkdir()
        plan = list(updates.user_plan())
        self.assertEqual(len(plan), 1)
        self.assertEqual(plan[0][-1], "gh-personal")

    def test_corrupt_receipt_is_not_an_empty_inventory(self):
        path = self.home / ".claude/plugins/installed_plugins.json"
        path.parent.mkdir(parents=True)
        path.write_text("{")
        with self.assertRaisesRegex(ValueError, "cannot read installation receipt"):
            list(updates.user_plan())

    def test_filter_claude_scopes(self):
        path = self.home / ".claude/plugins/installed_plugins.json"
        path.parent.mkdir(parents=True)
        path.write_text(
            json.dumps(
                {
                    "plugins": {
                        "new@vendor": [{"scope": "user"}],
                        "other@vendor": [{"scope": "project"}],
                    }
                }
            )
        )
        plan = list(updates.user_plan())
        self.assertEqual(
            plan[-1], ["claude", "plugin", "update", "--scope", "user", "new@vendor"]
        )
        self.assertEqual(len(plan), 2)
