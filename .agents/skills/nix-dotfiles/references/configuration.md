# Package and command reference

## Packages and settings

| What to look for | Where it lives |
| --- | --- |
| CLI tools and workstation package lists | [Home Manager packages](../../../../modules/home/packages/) |
| Per-app settings | [Home Manager modules](../../../../modules/home/); for example, [Ghostty](../../../../modules/home/ghostty/default.nix) selects the unstable package and imports its [terminal settings](../../../../modules/home/ghostty/_settings.nix). |
| Package versions and patches | [`flake.lock`](../../../../flake.lock) pins the inputs. [Package sets](../../../../modules/flake/package-sets.nix) select stable or unstable nixpkgs; [overlays](../../../../modules/flake/_overlays/default.nix) patch dependencies. |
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

