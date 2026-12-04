#!/usr/bin/env python3
"""Plan and run updates using package ownership, never by executing a downloaded binary to identify it."""

import argparse
import json
import os
from pathlib import Path
import re
import shlex
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
# meta.position distinguishes our recipe from a wrapper around a nixpkgs recipe.
TARGETS = """ps: builtins.listToAttrs (builtins.concatMap (name:
  let p = ps.${name}; in
  if p ? dotfilesUpdateHook || p ? dotfilesUpdateArgs ||
     (p ? src && builtins.match ".*/modules/flake/_pkgs/.*" (p.meta.position or "") != null)
  then [{ inherit name; value = { args = p.dotfilesUpdateArgs or []; hook = p.dotfilesUpdateHook or null; }; }]
  else []) (builtins.attrNames ps))"""


def read_json(path):
    try:
        return json.loads(path.read_text())
    except (OSError, ValueError) as exc:
        raise ValueError(f"cannot read installation receipt {path}: {exc}") from exc


def nix_plan(names):
    system = subprocess.check_output(
        ["nix", "eval", "--impure", "--raw", "--expr", "builtins.currentSystem"],
        text=True,
    )
    result = subprocess.check_output(
        [
            "nix",
            "eval",
            "--no-write-lock-file",
            "--json",
            f".#packages.{system}",
            "--apply",
            TARGETS,
        ],
        cwd=ROOT,
    )
    try:
        targets = json.loads(result)
    except ValueError as exc:
        raise ValueError("invalid package inventory returned by nix eval") from exc
    for name in names or sorted(targets):
        if name not in targets:
            raise ValueError(
                f"{name}: not a locally updatable package output on {system}"
            )
        spec = targets[name]
        yield (
            ["python3", spec["hook"]]
            if spec["hook"]
            else ["nix-update", "--flake", *spec["args"], name]
        )


def entries(root):
    return sorted(root.iterdir()) if root.is_dir() else []


def user_plan():
    home = Path.home().resolve()
    data = Path(os.environ.get("XDG_DATA_HOME", home / ".local/share"))

    # Nix and Home Manager can own an entire directory, or individual entries.
    def local(path):
        return path.resolve().is_relative_to(home)

    def populated(path):
        return local(path) and any(
            not p.name.startswith(".") and local(p) for p in entries(path)
        )

    def managed(cmd, pkg, args):
        if shutil.which(cmd):
            return [cmd, *args]
        return [
            "nix",
            "shell",
            "--inputs-from",
            ".",
            f"nixpkgs#{pkg}",
            "-c",
            cmd,
            *args,
        ]

    owners = set()

    def owns_links(path):
        for entry in entries(path):
            if entry.is_file():
                owners.add(entry.resolve())

    cargo = Path(
        os.environ.get("CARGO_INSTALL_ROOT")
        or os.environ.get("CARGO_HOME")
        or home / ".cargo"
    )
    if local(cargo) and any(
        (cargo / f).is_file() and (cargo / f).stat().st_size
        for f in (".crates2.json", ".crates.toml")
    ):
        yield [
            "nix",
            "shell",
            "--inputs-from",
            ".",
            "nixpkgs#cargo-update",
            "nixpkgs#cargo",
            "nixpkgs#rustc",
            "nixpkgs#stdenv.cc",
            "-c",
            "cargo",
            "install-update",
            "-a",
            "-g",
            "--cargo-dir",
            str(cargo),
        ]
        # Only binaries recorded by Cargo are owned by the Cargo updater.
        receipt = cargo / ".crates2.json"
        if receipt.exists():
            for crate in read_json(receipt)["installs"].values():
                owners.update((cargo / "bin" / b).resolve() for b in crate["bins"])

    uv = Path(os.environ.get("UV_TOOL_DIR", data / "uv/tools"))
    if populated(uv):
        yield managed("uv", "uv", ["tool", "upgrade", "--all"])
        for tool in entries(uv):
            owns_links(tool / "bin")
    for base in {
        Path(os.environ.get("PIPX_HOME", data / "pipx")),
        home / ".local/pipx",
    }:
        if populated(base / "venvs"):
            yield [
                "env",
                f"PIPX_HOME={base}",
                *managed("pipx", "pipx", ["upgrade-all"]),
            ]
            for tool in entries(base / "venvs"):
                owns_links(tool / "bin")

    # npm may be configured for a Nix prefix (read-only). Include the shell's
    # legacy user prefix as well as npm's configured one, without touching either if empty.
    prefixes = {home / ".npm-global", home / ".local"}
    if shutil.which("npm"):
        prefixes.add(
            Path(subprocess.check_output(["npm", "prefix", "-g"], text=True).strip())
        )
    for prefix in sorted(prefixes):
        if populated(prefix / "lib/node_modules"):
            yield managed(
                "npm", "nodejs", ["update", "--global", "--prefix", str(prefix)]
            )
            for entry in entries(prefix / "bin"):
                if entry.resolve().is_relative_to(
                    (prefix / "lib/node_modules").resolve()
                ):
                    owners.add(entry.resolve())
    bun_global = Path(os.environ.get("BUN_INSTALL", home / ".bun")) / "install/global"
    if local(bun_global) and (bun_global / "package.json").is_file():
        yield managed("bun", "bun", ["update", "--cwd", str(bun_global)])
    pnpm_home = Path(os.environ.get("PNPM_HOME", data / "pnpm"))
    if populated(pnpm_home / "global"):
        yield managed("pnpm", "pnpm", ["update", "--global", "--latest"])

    go_bin = Path(
        os.environ.get("GOBIN")
        or Path(os.environ.get("GOPATH", str(home / "go")).split(os.pathsep)[0]) / "bin"
    )
    if populated(go_bin):
        yield [
            "nix",
            "shell",
            "--inputs-from",
            ".",
            "nixpkgs#gup",
            "nixpkgs#go",
            "-c",
            "gup",
            "update",
        ]
        owns_links(go_bin)
    # RubyGems may use a store GEM_HOME. Restrict updates to gems already
    # installed in a writable user gem home rather than updating system gems.
    gem_homes = set(entries(data / "gem/ruby") + entries(home / ".gem/ruby"))
    if os.environ.get("GEM_HOME"):
        gem_homes.add(Path(os.environ["GEM_HOME"]))
    for gem_home in sorted(gem_homes):
        if populated(gem_home / "specifications"):
            yield [
                "env",
                f"GEM_HOME={gem_home}",
                f"GEM_PATH={gem_home}",
                *managed("gem", "ruby", ["update", "--no-document"]),
            ]
            owns_links(gem_home / "bin")
    gh = data / "gh/extensions"
    for ext in entries(gh):
        if local(ext) and ext.is_dir():
            yield managed("gh", "gh", ["extension", "upgrade", "--", ext.name])
    claude = (
        Path(os.environ.get("CLAUDE_CONFIG_DIR", home / ".claude"))
        / "plugins/installed_plugins.json"
    )
    if local(claude) and claude.is_file():
        plugins = read_json(claude)["plugins"]
        names = sorted(
            name
            for name, installs in plugins.items()
            if any(i["scope"] == "user" for i in installs)
        )
        if names:
            yield ["claude", "plugin", "marketplace", "update"]
        for name in names:
            if not re.fullmatch(r"[\w.][\w.@-]*", name):
                raise ValueError("invalid user plugin name in Claude receipt")
            yield ["claude", "plugin", "update", "--scope", "user", name]
    settings = (
        Path(os.environ.get("PI_CODING_AGENT_DIR", home / ".pi/agent"))
        / "settings.json"
    )
    if settings.is_file():
        for pkg in read_json(settings).get("packages", []):
            source = pkg if isinstance(pkg, str) else pkg["source"]
            if source.startswith(("npm:", "git:", "https://", "github:")):
                yield ["pi", "update", "--no-approve", "--extension", source]
            elif not source.startswith("/nix/store/"):
                raise ValueError(
                    "Pi extension from local checkout: update its owning project or declare it in Nix"
                )

    # A copied tool has no trustworthy upstream. Refuse a green sweep rather
    # than guessing a download URL, or executing updater scripts found in HOME.
    for directory in (
        home / "bin",
        home / ".local/bin",
        cargo / "bin",
        home / "Applications",
    ):
        for path in entries(directory):
            try:
                target = path.resolve(strict=True)
                executable = target.is_file() and (
                    os.access(target, os.X_OK) or path.suffix.lower() == ".appimage"
                )
            except (OSError, RuntimeError) as exc:
                raise ValueError(
                    f"cannot identify installed file {path}: {exc}"
                ) from exc
            if executable and target.is_relative_to(home) and target not in owners:
                raise ValueError(
                    f"{path}: no update owner; package it in Nix or use a supported manager"
                )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=["nix", "user", "plan"])
    parser.add_argument("names", nargs="*")
    args = parser.parse_args()
    commands = []
    if args.mode != "user":
        commands.extend(nix_plan(args.names))
    if args.mode != "nix":
        if not sys.platform.startswith("linux"):
            parser.error("user package updates are Linux-only")
        commands.extend(user_plan())
    failed = False
    for cmd in commands:
        # Pi sources can contain private URLs. Do not copy them into the plan/log.
        label = (
            [*cmd[:-1], "<installed source>"] if cmd[:2] == ["pi", "update"] else cmd
        )
        print(shlex.join(label), flush=True)
        if args.mode != "plan":
            try:
                failed |= subprocess.run(cmd, cwd=ROOT).returncode != 0
            except OSError as exc:
                print(exc, file=sys.stderr)
                failed = True
    return int(failed)


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, KeyError, subprocess.CalledProcessError) as exc:
        sys.exit(str(exc))
