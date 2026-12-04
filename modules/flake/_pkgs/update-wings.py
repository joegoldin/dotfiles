#!/usr/bin/env python3
"""Refresh both Linux release assets before changing the shared version."""

import json
from pathlib import Path
import re
import subprocess


def main():
    recipe = Path(__file__).with_name("calagopus-wings.nix")
    text = recipe.read_text()
    tag = subprocess.check_output(
        ["gh", "api", "repos/calagopus/wings/releases/latest", "--jq", ".tag_name"],
        text=True,
    ).strip()
    version = re.fullmatch(r"release-(\d+\.\d+\.\d+)", tag)
    if not version:
        raise ValueError(f"unexpected Wings release tag: {tag}")
    old = re.search(r'  version = "(\d+\.\d+\.\d+)";', text)[1]
    if tuple(map(int, version[1].split("."))) <= tuple(map(int, old.split("."))):
        return
    for arch in ("x86_64", "aarch64"):
        url = f"https://github.com/calagopus/wings/releases/download/{tag}/wings-rs-{arch}-linux"
        result = subprocess.check_output(
            ["nix", "store", "prefetch-file", "--json", url]
        )
        try:
            sri = json.loads(result)["hash"]
        except (ValueError, KeyError) as exc:
            raise ValueError(f"invalid prefetch result for {arch}") from exc
        text, count = re.subn(
            rf'(arch = "{arch}";\s+hash = ")[^"]+(";)', rf"\g<1>{sri}\2", text
        )
        if count != 1:
            raise ValueError(f"expected one hash for {arch}")
    recipe.write_text(
        text.replace(f'  version = "{old}";', f'  version = "{version[1]}";')
    )


if __name__ == "__main__":
    main()
