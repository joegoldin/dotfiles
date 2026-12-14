# dotfiles

My NixOS, nix-darwin, and Home Manager configurations. I share shell tools
across machines and select desktop apps, services, and hardware support per
host. Several flake inputs are private; this is a reference for how I set up
my machines, not a configuration you can build unchanged.

## Start here

| What you need | Read |
| --- | --- |
| Tutorial: follow a setting from module to application | [Trace the Ghostty configuration](guide/trace-ghostty.md). No build or private input access needed. |
| How-to: change or operate a machine | [Build before switching](guide/build-before-switching.md). |
| Reference: find a package, build command or update gate | [Package and command reference](guide/configuration-reference.md). The `build-to-*` recipes **activate on the remote host**. |
| Explanation: understand how hosts share settings | [How hosts share settings](guide/composition.md). |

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
