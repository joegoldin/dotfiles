#!/usr/bin/env python3
"""Set Rex's native global shortcuts without owning its whole shortcut store."""

import argparse
import json
import os
from pathlib import Path
import tempfile

SHORTCUTS = {
    "client.visibility.toggle": "ctrl+cmd+r",
    "client.quick_terminal.toggle": "ctrl+cmd+t",
}


def update(path):
    original = path.read_bytes() if path.exists() else None
    if original is None:
        data = {"version": 1, "migrations": [], "layer": {"name": "settings"}}
    else:
        try:
            data = json.loads(original)
        except ValueError as error:
            raise ValueError("invalid Rex shortcut JSON; leaving it unchanged") from error
    if data["version"] != 1 or data["layer"]["name"] != "settings":
        raise ValueError("unrecognized Rex shortcut store; leaving it unchanged")
    layer = data["layer"]
    bindings = layer.get("bindings") or []
    updated = []
    for binding in bindings:
        if binding["action"] in SHORTCUTS and not binding.get("mode"):
            continue
        if not binding.get("mode") and binding["keys"][0] in SHORTCUTS.values():
            raise ValueError(f'{binding["keys"][0]} is already used by {binding["action"]} in Rex Settings')
        updated.append(binding)
    updated.extend(
        {"action": action, "keys": [key], "source": "settings"}
        for action, key in SHORTCUTS.items()
    )
    if bindings == updated:
        return
    layer["bindings"] = updated
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, candidate = tempfile.mkstemp(prefix=".shortcuts-", suffix=".json", dir=path.parent)
    try:
        with os.fdopen(fd, "w") as stream:
            json.dump(data, stream, indent=2)
            stream.write("\n")
        # The app can edit the same file. Do not replace an edit made while we merged.
        if (path.read_bytes() if path.exists() else None) != original:
            raise ValueError("Rex shortcuts changed during activation; retry the switch")
        os.replace(candidate, path)
    finally:
        Path(candidate).unlink(missing_ok=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("store", type=Path)
    args = parser.parse_args()
    try:
        update(args.store)
    except (OSError, ValueError, KeyError, TypeError, IndexError) as error:
        parser.exit(1, f"Rex shortcuts: {error}\n")


if __name__ == "__main__":
    main()
