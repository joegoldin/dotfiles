#!/usr/bin/env python3
"""Exercise successive Home Manager activations without touching a real profile."""
import json
from pathlib import Path
import subprocess
import sys
import tempfile

import json5

script, parser, store_file = sys.argv[1:]
with tempfile.TemporaryDirectory() as tmp:
    root = Path(tmp)
    live, state, source = (root / name for name in ('gram/settings.jsonc', 'state/base', 'source'))

    def activate(defaults, ok=True):
        source.write_text(json.dumps(defaults))
        run = subprocess.run(['node', script, parser, source, live, state], capture_output=True)
        assert (run.returncode == 0) == ok, run.stderr

    live.parent.mkdir()
    live.symlink_to(store_file)
    defaults = {'tabs': {'color': False, 'icons': False}, 'old': 'value', 'keep': 1, 'removed_group': {'x': 1}}
    activate(defaults)
    assert live.is_file() and not live.is_symlink()
    live.write_text('// mine\n{"tabs": {"color": true, "icons": false,}, "old": "edited", "extra": 1, "removed_group": {"x": 2, "ui": 3}, "keep": 99,}\n')
    activate({'tabs': {'color': 'new', 'icons': True}, 'added': 2, 'keep': 1})
    assert json5.loads(live.read_text()) == {'tabs': {'color': 'new', 'icons': True}, 'extra': 1, 'added': 2, 'keep': 99, 'removed_group': {'ui': 3}}
    assert '// mine' in live.read_text()
    original = live.read_bytes()
    activate(json.loads(state.read_text()))
    assert live.read_bytes() == original
    live.write_text('{broken')
    saved = state.read_bytes()
    activate({'different': True}, False)
    assert live.read_text() == '{broken' and state.read_bytes() == saved
    live.unlink()
    activate([{'bindings': {}}])
    live.write_text('[/* custom */ {"bindings":{"x":"my action"}}]')
    activate([{'bindings': {}}])
    assert '/* custom */' in live.read_text()
    activate([{'bindings': {'y': 'new action'}}])
    assert json.loads(live.read_text()) == [{'bindings': {'y': 'new action'}}]
    live.unlink()
    live.symlink_to(source)
    activate([], False)
    assert live.is_symlink()
