# Package and command reference

## Packages and settings

| What to look for | Where it lives |
| --- | --- |
| CLI tools and workstation package lists | [Home Manager packages](../../../../modules/home/packages/) |
| Per-app settings | [Home Manager modules](../../../../modules/home/); for example, [Ghostty](../../../../modules/home/ghostty/default.nix) selects the unstable package and imports its [terminal settings](../../../../modules/home/ghostty/_settings.nix). |
| Package versions and patches | [`flake.lock`](../../../../flake.lock) pins the inputs. [Package sets](../../../../modules/flake/package-sets.nix) select stable or unstable nixpkgs; [overlays](../../../../modules/flake/overlays/_lib/default.nix) patch dependencies. |
| Local packages | [Recipes](../../../../modules/flake/_pkgs/default.nix) are available to modules as `customPackages`. For example, [MonMux](../../../../modules/flake/_pkgs/monmux.nix) is a local recipe you can build with `nix build .#monmux`. |
| Mac applications | [Homebrew casks](../../../../modules/hosts/torrent/homebrew.nix) and [Mac App Store selections](../../../../modules/hosts/torrent/apps.nix) |
| AI tools | [Agent modules](../../../../modules/ai/) adapt the shared [agent-skills](https://github.com/joegoldin/agent-skills) profiles to these hosts. |

### On-demand Linux ML shell

On Linux, PyTorch, torchvision, Transformers, datasets, scikit-learn, and
Weights & Biases live in an [optional shell](../../../../modules/ai/_ml-python.nix), not
the default host profile. `nix develop .#ml` uses this flake’s unstable pin;
`devenv --profile ml shell` uses `devenv.lock`.

## Build and update commands

In the [Justfile](../../../../Justfile), `just build` builds without activating,
`just boot` selects the next NixOS boot generation, and `just switch` activates
now. The `build-to-*` recipes **switch the remote host**, even when the build
runs locally. `deploy-*` is for first installs.

On Linux, `just update-plan` previews the package and tool targets.
`just update-all` updates flake inputs, refreshes Punktfunk and Gram Cargo
vendor hashes, and updates eligible local recipes. It builds without
activating and scans the resulting Nix runtime closure with SBOMnix and Grype.
High or Critical findings, build failures, and scan failures stop the sweep
before Linux user-tool updates. Use `just audit-closure /nix/store/…` to
rescan a built closure. The five reviewed glibc findings stay visible but
are non-blocking only for the exact derivation listed in
[`_review-closure-findings.py`](../../../../modules/nix/_review-closure-findings.py).

The scan only covers components identifiable in that closure. It can miss
bundled dependencies or flag fixes that were backported without a version
bump. It does not cover Homebrew or independently installed user tools.
Manually pinned KiCad add-ons and hardware forks still need separate updates.

## Choose a host and a check

The local `just` recipes use `nh` and this checkout. They select `torrent` on macOS. On Linux the Justfile selects `farum-azula` on aarch64, recognizes specific x86 hostnames, and falls back to `elphael`. To evaluate or build a different machine, name its flake output. `deploy-*` recipes are first installs; inspect the target disk configuration and verify backups before using one. Private `github:` inputs require GitHub repository access. The Justfile uses the authenticated `gh` CLI; a direct `nix` invocation needs equivalent access to those inputs. SSH access alone is not enough.

| Question | Command |
| --- | --- |
| Does the target evaluate without a system build? | `nix eval --raw .#nixosConfigurations.elphael.config.system.build.toplevel.drvPath --option allow-import-from-derivation false` (use `darwinConfigurations.torrent` for the Mac). |
| Do the flake outputs evaluate? | `nix flake check --no-build --all-systems --option allow-import-from-derivation false`. This does not build the host closures. |
| Do the current platform’s checks build? | `just check` formats the Nix tree, validates the flake, then builds the checks. It is not a read-only review command. |
| Do the package outputs build? | `just fast-build packages` builds the current platform’s package outputs without activation. |
| Update one input or all of them? | `nix flake update <input>` for a named input; `just flake-update` refreshes all flake inputs and the local Cargo vendor hashes. Compare built closures with `nvd diff` before switching. |

## Agent profiles and subsystem entry points

[agent-skills](https://github.com/joegoldin/agent-skills) owns the shared Pi, Claude Code, Codex, and Antigravity profiles. For example, its [Pi profile](https://github.com/joegoldin/agent-skills/blob/main/modules/pi-profile.nix) enables the statusline and Auto mode. [This checkout’s Pi module](../../../../modules/ai/pi.nix) imports that profile, selects Bolt, and supplies the voice recorder and credential paths. The other [host modules](../../../../modules/ai/) add their own integrations, including MCP configuration.

`just update-pi` works on the sibling pi-nix checkout; it neither publishes a change nor activates one. After publishing pi-nix and pinning it in agent-skills, refresh both `agent-skills` and `agent-skills/pi-nix` here: [the flake](../../../../flake.nix) sets the nested Pi input URL. Build `.#checks.x86_64-linux.pi-manager-template` to check the packaged launcher against Rennala’s controller. It checks the version contract, not interactive rendering.

| Subsystem | Start here |
| --- | --- |
| Terminal and editor | [Rex](../../../../modules/home/rex/default.nix), [Linux service](../../../../modules/home/rex/linux.nix), [Mac integration](../../../../modules/home/rex/darwin.nix), [Gram settings and extensions](../../../../modules/home/gram/_lib/) |
| User scripts and disposable guests | [Script builder](../../../../modules/home/bin/_module.nix) and [microVM generator and fixtures](../../../../modules/_data/microvm/) |
| Recovery and deployment | [Tailnet unlock](../../../../modules/services/tailnet-unlock/default.nix), [Elphael’s initrd SSH setup](../../../../modules/hosts/elphael/unlock.nix), [Rennala’s disk layout](../../../../modules/hosts/rennala/_disk-config.nix), and the [deployment recipes](../../../../Justfile) |
| Pi Manager | [Rennala’s controller](../../../../modules/hosts/rennala/pi-manager/default.nix) and [its launcher check](../../../../modules/hosts/rennala/pi-manager/checks.nix) |
