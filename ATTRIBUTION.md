# Attribution

## Code adapted from other projects

- [mkWindowsApp](modules/flake/_pkgs/mkwindowsapp/) is vendored from Emmanuel Rosa’s [erosanix](https://github.com/emmanuelrosa/erosanix/tree/master/pkgs/mkwindowsapp) (MIT). Its Wine wrapper builds on [lucasew’s `wrapWine.nix`](https://github.com/lucasew/nixcfg/blob/fd523e15ccd7ec2fd86a3c9bc4611b78f4e51608/packages/wrapWine.nix).
- [mac-app-util](modules/flake/_pkgs/mac-app-util/mac-app-util.py) is a Python port of [Hraban Luyat’s Common Lisp program](https://github.com/hraban/mac-app-util). The original runtime could not allocate its memory on macOS 27. The port retains the upstream license (AGPL-3.0, © Hraban Luyat); the repository’s [MIT license](LICENSE.md) does not replace it.
- [watchyt](modules/home/bin/_scripts/watchyt.nix) adapts [bradautomates/claude-video](https://github.com/bradautomates/claude-video) (MIT). This version uses Home Manager packages instead of the Homebrew installer and AudioMemo instead of the bundled Whisper client.
- An [earlier Fish configuration](https://github.com/joegoldin/dotfiles/blob/f21672b0734ebbc422f8b2dfa7b45c9388859af6/modules/home/packages/default.nix#L213) included `__llm_cmdcomp` from [CGamesPlay/llm-cmd-comp](https://github.com/CGamesPlay/llm-cmd-comp) (Apache-2.0). The binding is no longer in the current configuration.

## Projects behind the configuration

| Part of the repo | Projects |
| --- | --- |
| Packages, systems, and user environments | [Nixpkgs](https://github.com/NixOS/nixpkgs) supplies packages and NixOS modules. [nix-darwin](https://github.com/nix-darwin/nix-darwin) configures macOS; [Home Manager](https://github.com/nix-community/home-manager) configures user environments on both platforms. |
| Module layout | The layout draws on [the dendritic pattern](https://github.com/mightyiam/dendritic). [flake-parts](https://github.com/hercules-ci/flake-parts) supplies the flake module system, [import-tree](https://github.com/vic/import-tree) loads the modules, and [Den](https://github.com/denful/den) selects features for each host and user. |
| Steam Deck and Raspberry Pi | [Jovian-NixOS](https://github.com/Jovian-Experiments/Jovian-NixOS) supports the Steam Deck; [nixos-raspberrypi](https://github.com/nvmd/nixos-raspberrypi) provides kernel and boot support for the Pi. |
| Disks and secrets | [disko](https://github.com/nix-community/disko) describes disk layouts. [agenix](https://github.com/ryantm/agenix) decrypts the secrets each host is allowed to use. |

See [`flake.nix`](flake.nix) for the full list of flake inputs and [`flake.lock`](flake.lock) for their pinned revisions.
