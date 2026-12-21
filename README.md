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
[Justfile](Justfile) **switch the remote host** by default.

Pass `--build-on HOST` or `--build-on USER@HOST` to any of these recipes to
choose an SSH builder without changing the target. The builder must support
the target platform. For example, to build on Elphael and select the new
system for Malenia's next boot without switching the running session:

```fish
just build-to-malenia 192.168.8.200 --build-on elphael --boot-only --keep-going
```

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

See [Attribution](ATTRIBUTION.md) for code credits and upstream projects.
