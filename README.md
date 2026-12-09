# dotfiles

My NixOS, nix-darwin, and Home Manager configurations. I share shell tools
across machines and select desktop apps, services, and hardware support per
host. Several flake inputs are private; this is a reference for how I set up
my machines, not a configuration you can build unchanged.

## Layout and composition

Each [host](modules/hosts/) and [user](modules/users/) selects features from
[Den](https://github.com/denful/den) aspects. import-tree loads the Nix modules
automatically; paths prefixed with `_` hold helpers that a module imports
explicitly.

## Packages and settings

| What to look for | Where it lives |
| --- | --- |
| CLI tools and workstation package lists | [Home Manager packages](modules/home/packages/) |
| Per-app settings | [Home Manager modules](modules/home/); for example, [Ghostty](modules/home/ghostty/default.nix) selects the unstable package and imports its [terminal settings](modules/home/ghostty/_settings.nix). |
| Package versions and patches | [`flake.lock`](flake.lock) pins the inputs. [Package sets](modules/flake/package-sets.nix) select stable or unstable nixpkgs; [overlays](modules/flake/_overlays/default.nix) patch dependencies. |
| Local packages | [Recipes](modules/flake/_pkgs/default.nix) are available to modules as `customPackages`. For example, [MonMux](modules/flake/_pkgs/monmux.nix) is a local recipe you can build with `nix build .#monmux`. |
| Mac applications | [Homebrew casks](modules/hosts/torrent/homebrew.nix) and [Mac App Store selections](modules/hosts/torrent/apps.nix) |
| AI tools | [Agent modules](modules/ai/) adapt the shared [agent-skills](https://github.com/joegoldin/agent-skills) profiles to these hosts. |

### On-demand Linux ML shell

On Linux, PyTorch, torchvision, Transformers, datasets, scikit-learn, and
Weights & Biases live in an [optional shell](modules/ai/_ml-python.nix), not
the default host profile. `nix develop .#ml` uses this flake’s unstable pin;
`devenv --profile ml shell` uses `devenv.lock`.

## Usage

In the [Justfile](Justfile), `just build` builds without activating,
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
[`_review-closure-findings.py`](modules/nix/_review-closure-findings.py).

The scan only covers components identifiable in that closure. It can miss
bundled dependencies or flag fixes that were backported without a version
bump. It does not cover Homebrew or independently installed user tools.
Manually pinned KiCad add-ons and hardware forks still need separate updates.

## Attribution

- mkWindowsApp (`modules/flake/_pkgs/mkwindowsapp/`): a Nix function
  for installing Wine-compatible Windows applications, vendored from
  [emmanuelrosa/erosanix](https://github.com/emmanuelrosa/erosanix/tree/master/pkgs/mkwindowsapp)
  by Emmanuel Rosa (MIT), itself based on
  [lucasew/nixcfg's wrapWine.nix](https://github.com/lucasew/nixcfg/blob/fd523e15ccd7ec2fd86a3c9bc4611b78f4e51608/packages/wrapWine.nix).
- mac-app-util (`modules/flake/_pkgs/mac-app-util/`): a Python port of
  [hraban/mac-app-util](https://github.com/hraban/mac-app-util)
  (© Hraban Luyat, AGPL-3.0; this component keeps its upstream license
  while the rest of the repo is MIT). Ported because the Common Lisp
  original can't run on macOS 27.
- watchyt (`modules/home/bin/_scripts/watchyt.nix`): customized port of
  [bradautomates/claude-video](https://github.com/bradautomates/claude-video)
  (MIT).
- llm-cmd-comp fish binding (`modules/home/fish/_init.nix`): the
  `__llm_cmdcomp` function is from
  [CGamesPlay/llm-cmd-comp](https://github.com/CGamesPlay/llm-cmd-comp)
  (Apache-2.0).

## License

[MIT](./LICENSE.md)
