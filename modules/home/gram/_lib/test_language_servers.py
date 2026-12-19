#!/usr/bin/env python3
"""Check Gram's server commands without allowing a download fallback."""
import json
import os

servers = json.loads(os.environ['servers'])
for name, server in servers.items():
    path = server['binary']['path']
    assert os.path.isfile(path) and os.access(path, os.X_OK), (name, path)

assert servers['docker-language-server']['binary']['arguments'] == ['start', '--stdio']
for name in ('eslint', 'vtsls', 'tailwindcss-language-server', 'dockerfile-language-server'):
    assert servers[name]['binary']['arguments'] == ['--stdio'], name
