# dotfiles

My NixOS, nix-darwin, and Home Manager configurations. I share shell tools
across machines and select desktop apps, services, and hardware support per
host. Several flake inputs are private; this is a reference for how I set up
my machines, not a configuration you can build unchanged.

## Start here

Start in [`modules/hosts/`](modules/hosts/) to see what runs on a particular
machine. For an app setting, look in [`modules/home/`](modules/home/) instead.
For example, the [Ghostty module](modules/home/ghostty/default.nix) picks the
Linux package, but its [settings file](modules/home/ghostty/_settings.nix)
sets the font and keybindings. You can follow both without building the flake.

| What you need | Read |
| --- | --- |
| See which settings a host inherits | [How hosts share settings](.agents/skills/nix-dotfiles/SKILL.md#how-hosts-share-settings) |
| Follow a terminal setting back to its source | [Trace a Ghostty setting](.agents/skills/nix-dotfiles/SKILL.md#trace-a-ghostty-setting) |
| Find a package recipe or check what an update will change | [Packages and update commands](.agents/skills/nix-dotfiles/SKILL.md#find-packages-and-update-commands) |
| Test a host change without activating it | [Build before switching](.agents/skills/nix-dotfiles/SKILL.md#build-before-switching) |

## Building a change

On a configured machine, `just build` builds its system without changing the
running configuration. Use `just switch` to activate it now, or `just boot`
on NixOS to use it on the next boot. The `build-to-*` recipes in the
[Justfile](Justfile) **switch the remote host**, even when the build runs locally.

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
