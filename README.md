# dotfiles

My NixOS, nix-darwin, and Home Manager configurations. I share shell tools
across machines and select desktop apps, services, and hardware support per
host. Several flake inputs are private; this is a reference for how I set up
my machines, not a configuration you can build unchanged.

## How the configuration fits together

[Elphael](modules/hosts/elphael/) is my Plasma desktop, [Torrent](modules/hosts/torrent/)
is my Mac, and [Malenia](modules/hosts/malenia/) is my Steam Deck. They share a
shell setup, but only the Deck needs Jovian and only the Mac needs Homebrew.
The [host directories](modules/hosts/) also cover servers and a Raspberry Pi robot.

The layout follows the [dendritic pattern](https://github.com/mightyiam/dendritic):
files contribute to one flake-parts configuration, grouped by feature rather
than copied into each machine. `import-tree` loads the Nix modules under
[`modules/`](modules/); paths starting with `_` are for explicit imports.
[Den](https://github.com/denful/den) handles a different job: deciding which
features belong to which host or user. Den calls a feature an *aspect*. An
aspect can contain NixOS, nix-darwin, and Home Manager settings together.
Loading its definition does not install it everywhere.

For example, [Elphael’s `includes` list](modules/hosts/elphael/default.nix)
selects `den.aspects.ghostty`. The [Ghostty aspect](modules/home/ghostty/default.nix)
selects the Linux package and reads its font and keybindings from
[`_settings.nix`](modules/home/ghostty/_settings.nix). By contrast,
[my user aspect](modules/users/joe.nix) selects Fish and Git, so those follow
my account rather than a particular desktop.

## Start here

| What you need | Read |
| --- | --- |
| See which settings a host inherits | [How hosts share settings](.agents/skills/nix-dotfiles/SKILL.md#how-hosts-share-settings) and the [module guide](.agents/skills/nix-dotfiles/references/composition.md) |
| Follow a terminal setting back to its source | [Trace a Ghostty setting](.agents/skills/nix-dotfiles/SKILL.md#trace-a-ghostty-setting) |
| Find a package recipe or check what an update will change | [Packages and update commands](.agents/skills/nix-dotfiles/SKILL.md#find-packages-and-update-commands) |
| Test a host change without activating it | [Build before switching](.agents/skills/nix-dotfiles/SKILL.md#build-before-switching) |

## Building a change

On a configured machine, `just build` builds its system without changing the
running configuration. Use `just switch` to activate it now, or `just boot`
on NixOS to use it on the next boot. The `build-to-*` recipes in the
[Justfile](Justfile) **switch the remote host**, even when the build runs locally.

For a specific machine, you can build its output directly. This builds
Rennala without switching it or creating a `result` link:

```fish
nix build --no-link .#nixosConfigurations.rennala.config.system.build.toplevel
```

## Packages and updates

[`flake.lock`](flake.lock) pins the inputs. The [package sets](modules/flake/package-sets.nix)
supply stable and unstable nixpkgs; [local recipes](modules/flake/_pkgs/) supply
`customPackages`. On Linux, `nix develop .#ml` opens the optional Python ML
environment without adding PyTorch to the host profile.

On Linux, `just update-plan` previews an update. `just update-all` refreshes
inputs and packages, builds the host, and scans its closure before updating
user tools. A failed build, a failed scan, or a blocking finding stops the
sweep. The [command reference](.agents/skills/nix-dotfiles/references/configuration.md#build-and-update-commands)
explains what the scan covers and how to rerun it.

The [AI modules](modules/ai/) add host settings to the shared
[agent-skills](https://github.com/joegoldin/agent-skills) profiles. Pi itself
comes from [pi-nix](https://github.com/joegoldin/pi-nix): publish Pi first,
pin it in agent-skills, then update dotfiles. A lock update does not switch a
running host or session.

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
