#!/usr/bin/env python3
"""Check the managed profile against Gram's pinned defaults and Nix syntax."""
import json
import os
import re
from pathlib import Path
import sys

import json5
from tree_sitter import Language, Parser, Query, QueryCursor
import tree_sitter_nix

src, injections = map(Path, sys.argv[1:])
settings = json.loads(os.environ['settings'])
keymap = json.loads(os.environ['keymap'])
defaults = json5.loads((src / 'assets/settings/default.jsonc').read_text(), allow_duplicate_keys=True)


def check_keys(config, schema, path=()):
    # These are maps keyed by user-selected language names and OpenType tags.
    if path in [('file_types',), ('buffer_font_features',)]:
        return
    for key, value in config.items():
        assert key in schema, '.'.join((*path, key))
        if isinstance(value, dict) and isinstance(schema[key], dict):
            check_keys(value, schema[key], (*path, key))


# The defaults file comments out optional terminal font fields. Validate the
# key against the pinned deserializer rather than treating the sample as a schema.
terminal_schema = (src / 'crates/settings/src/settings_content/terminal.rs').read_text()
assert re.search(r'pub font_family: Option<FontFamilyName>', terminal_schema)
defaults['terminal']['font_family'] = None
check_keys(settings, defaults)
assert settings['terminal']['shell'] == {'program': '/etc/profiles/per-user/test/bin/fish'}
assert settings['terminal']['font_family'] == settings['buffer_font_family'] == 'TX02 Nerd Font Mono'
assert (settings['buffer_font_size'], settings['ui_font_size']) == (15, 16)
assert settings['git']['split_diff'] is True
assert settings['base_keymap'] == 'JetBrains'
workspace = next(row for row in keymap if row.get('context') == 'Workspace')['bindings']
editor = next(row for row in keymap if row.get('context') == 'Editor && mode == full')['bindings']
assert workspace['shift shift'] == 'file_finder::Toggle'
assert workspace['ctrl-`'] == workspace['ctrl-shift-`'] == 'terminal_panel::ToggleFocus'
assert workspace['secondary-p'] == editor['secondary-p'] == 'command_palette::Toggle'
assert editor['secondary-shift-p'] == 'editor::ShowSignatureHelp'
assert editor['secondary-shift-r'] == 'editor::Format'
assert keymap[-1]['bindings']['secondary-q'] is None
assert keymap[-1]['bindings']['secondary-q secondary-q'] == 'gram::Quit'
assert next(row for row in keymap if row.get('context') == 'Terminal')['bindings']['shift-enter'] == ['terminal::SendText', '\x1b\r']

language = Language(tree_sitter_nix.language())
query = Query(language, injections.read_text())
# Exercise both quoted and indented strings; ordinary Nix strings must not match.
tree = Parser(language).parse(b'''{ fish = "f"; bash = ''b''; python = "p"; python-argparse = ''a''; description = "d"; }''')
assert not tree.root_node.has_error
matches = {(captures['content'][0].text.decode(), query.pattern_settings(i)['language'])
           for i, captures in QueryCursor(query).matches(tree.root_node)}
assert matches == {('f', 'fish'), ('b', 'bash'), ('p', 'python'), ('a', 'python')}, matches
