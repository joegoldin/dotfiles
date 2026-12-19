#!/usr/bin/env python3
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

SCRIPT = Path(__file__).with_name("merge-mac-shortcuts.py")
EXPECTED = {
    "client.visibility.toggle": ["ctrl+cmd+r"],
    "client.quick_terminal.toggle": ["ctrl+cmd+t"],
}


class MacShortcutsTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.store = Path(temp.name) / "Shortcuts" / "shortcuts.json"

    def run_merge(self):
        return subprocess.run([sys.executable, str(SCRIPT), str(self.store)],
                              capture_output=True, text=True)

    def write_store(self, bindings, version=1):
        data = {
            "version": version,
            "layer": {"name": "settings", "bindings": bindings,
                      "removals": [{"keys": ["cmd+k"], "action": "pane.clear"}]},
            "migrations": ["bracket-characters"],
        }
        self.store.parent.mkdir(exist_ok=True)
        self.store.write_text(json.dumps(data))
        return data

    def test_creates_store_and_does_not_rewrite_unchanged_file(self):
        result = self.run_merge()
        self.assertEqual(result.returncode, 0, result.stderr)
        data = json.loads(self.store.read_text())
        self.assertEqual(data["version"], 1)
        self.assertEqual(data["layer"]["name"], "settings")
        self.assertEqual({b["action"]: b["keys"] for b in data["layer"]["bindings"]}, EXPECTED)
        inode = self.store.stat().st_ino
        result = self.run_merge()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.store.stat().st_ino, inode)

    def test_replaces_managed_binding_and_preserves_other_settings(self):
        keep = {"action": "client.settings", "keys": ["ctrl+cmd+s"], "source": "settings"}
        previous = {"action": "client.quick_terminal.toggle", "keys": ["ctrl+alt+t"], "source": "settings"}
        old = self.write_store([keep, previous])
        result = self.run_merge()
        self.assertEqual(result.returncode, 0, result.stderr)
        merged = json.loads(self.store.read_text())
        self.assertEqual(merged["migrations"], old["migrations"])
        self.assertEqual(merged["layer"]["removals"], old["layer"]["removals"])
        unrelated, *managed = merged["layer"]["bindings"]
        self.assertEqual(unrelated, keep)
        self.assertEqual({b["action"]: b["keys"] for b in managed}, EXPECTED)

    def test_conflict_leaves_store_untouched(self):
        self.write_store([{"action": "client.settings", "keys": ["ctrl+cmd+r"]}])
        old = self.store.read_bytes()
        result = self.run_merge()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("already used by client.settings", result.stderr)
        self.assertEqual(self.store.read_bytes(), old)

    def test_unknown_version_and_invalid_json_leave_store_untouched(self):
        self.write_store([], version=2)
        for raw in [self.store.read_bytes(), b"{"]:
            with self.subTest(raw=raw):
                self.store.write_bytes(raw)
                self.assertNotEqual(self.run_merge().returncode, 0)
                self.assertEqual(self.store.read_bytes(), raw)


if __name__ == "__main__":
    unittest.main()
