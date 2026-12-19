#!/usr/bin/env python3
"""Refresh local vendor hashes for source inputs moved by flake update."""

import json
from pathlib import Path
import re
import subprocess
import sys
import tomllib
from urllib.parse import unquote, urlsplit


ROOT = Path(__file__).resolve().parents[2]
CRANE_HASHES = ROOT / "modules/system/_punktfunk/crane/git-hashes.json"
GRAM_HASH = ROOT / "modules/home/gram/_lib/vendor-hash.json"
NIX = ["nix", "--extra-experimental-features", "nix-command flakes"]


def nix(*args):
    return subprocess.check_output(
        [*NIX, *args],
        cwd=ROOT, text=True,
    )


def prefetch(source):
    url = urlsplit(source.removeprefix("git+"))
    if (
        url.scheme != "https" or not url.hostname or url.username is not None
        or not re.fullmatch(r"[a-f0-9]{40}", url.fragment)
    ):
        raise ValueError("Expected a public HTTPS Git source with a locked revision")
    remote = url._replace(query="", fragment="").geturl()
    print(f"Prefetching {remote} at {url.fragment}", flush=True)
    try:
        result = json.loads(nix(
            "shell", "--inputs-from", ".", "nixpkgs#nix-prefetch-git", "--command",
            "nix-prefetch-git", "--quiet", "--fetch-submodules", "--fetch-lfs",
            "--url", remote, "--rev", url.fragment,
        ))
        return result["hash"]
    except (subprocess.CalledProcessError, ValueError, KeyError) as error:
        raise ValueError(f"Could not prefetch a source hash for {remote} at {url.fragment}") from error


def refresh(src, hash_file):
    packages = tomllib.loads((src / "Cargo.lock").read_text())["package"]
    # Crane decodes the Cargo lockfile's URL encoding before looking up keys.
    sources = {unquote(p["source"]) for p in packages if p.get("source", "").startswith("git+")}
    packaging = (src / "packaging/nix/packages.nix").read_text()
    upstream = set(re.findall(
        r'(?m)^[ \t]*"(git\+[^"\n]+)"\s*=\s*"sha256-[A-Za-z0-9+/=]+";', packaging,
    ))
    try:
        old = json.loads(hash_file.read_text())
    except (OSError, ValueError) as error:
        raise ValueError(f"Could not read Crane hashes from {hash_file}: {error}") from error
    hashes = {
        source: old[source] if source in old else prefetch(source)
        for source in sorted(sources - upstream)
    }
    # Finish all fetches before touching the checked-in pins.
    if hashes != old:
        hash_file.write_text(json.dumps(hashes, indent=2) + "\n")
        print(f"Updated {hash_file}")


def gram_vendor_hash():
    # Use an intentionally wrong hash only in the isolated fetch. Do not write
    # it to the package or accept failures other than that fetch's hash mismatch.
    result = subprocess.run(
        [*NIX, "build", "--no-link", "--impure", "--expr", '''
          let
            flake = builtins.getFlake (toString ./.);
            pkgs = flake.inputs.nixpkgs-unstable.legacyPackages.${builtins.currentSystem};
            gram = import ./modules/home/gram/_lib/package.nix {
              inherit pkgs;
              src = flake.inputs.gram;
              rustOverlay = flake.inputs.gram-rust-overlay;
              cargoHash = pkgs.lib.fakeHash;
            };
          in gram.cargoDeps.vendorStaging
        '''], cwd=ROOT, text=True, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE,
    )
    match = re.search(
        r"hash mismatch in fixed-output derivation '[^'\n]*/[^'\n]*-gram-[^'\n]+-vendor-staging\.drv':\n"
        r"[^\n]*specified:[^\n]*\n[^\n]*got:\s*(sha256-[A-Za-z0-9+/=]+)",
        result.stderr,
    )
    if result.returncode == 0 or not match:
        print(result.stderr, file=sys.stderr, end="")
        raise ValueError("Could not determine Gram's vendor hash")
    return match.group(1)


def refresh_gram(rev, hash_file):
    try:
        old = json.loads(hash_file.read_text())
    except (OSError, ValueError) as error:
        raise ValueError(f"Could not read Gram vendor hash from {hash_file}: {error}") from error
    if old["rev"] != rev:
        print(f"Prefetching Gram Cargo dependencies at {rev}", flush=True)
        pinned = {"rev": rev, "hash": gram_vendor_hash()}
        hash_file.write_text(json.dumps(pinned, indent=2) + "\n")
        print(f"Updated {hash_file}")


def main():
    raw_inputs = nix(
        "eval", "--json", "--impure", "--no-write-lock-file", "--expr", '''
          let inputs = (builtins.getFlake (toString ./.)).inputs; in {
            punktfunk = inputs.punktfunk.outPath;
            gram = inputs.gram.rev;
          }
        ''',
    )
    try:
        inputs = json.loads(raw_inputs)
        punktfunk, gram = inputs["punktfunk"], inputs["gram"]
    except (ValueError, KeyError) as error:
        raise ValueError("Could not read locked Punktfunk and Gram inputs") from error
    refresh(Path(punktfunk), CRANE_HASHES)
    refresh_gram(gram, GRAM_HASH)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        raise SystemExit(f"Flake vendor hash update failed: {error}") from error
