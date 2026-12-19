# How a feature reaches a machine

## Follow Ghostty onto Elphael

1. The `outputs` line in [`flake.nix`](../../../../flake.nix) passes `import-tree ./modules` to `flake-parts.lib.mkFlake`. Each discovered `.nix` file contributes to that one top-level configuration. A directory is not an activation boundary. An underscore-prefixed path is a discovery boundary: `_settings.nix` does nothing until a module imports it.
2. [`den.nix`](../../../../modules/flake/den.nix) imports Den’s flake module. [Elphael](../../../../modules/hosts/elphael/default.nix) declares a host entity under `den.hosts.x86_64-linux.elphael` and lists its user. Its same-named aspect selects `den.aspects.ghostty` in `includes`. The entity identifies the machine; the aspect describes its configuration.
3. The [Ghostty aspect](../../../../modules/home/ghostty/default.nix) has a `homeManager` block. The `host-aspects` battery in `den.schema.host.includes` passes that block to the host’s users. On Linux the block enables Ghostty, selects `pkgs.unstable.ghostty`, and imports the shared settings. The Mac instead [reads those settings](../../../../modules/hosts/torrent/_ghostty.nix) to write Ghostty’s macOS config file.
4. Den assembles the selected modules into `nixosConfigurations.elphael`. The [user aspect](../../../../modules/users/joe.nix) contributes in the other direction: `provides.to-hosts` supplies the OS account and login keys through the `mutual-provider` battery. `den.schema.user.classes` selects Home Manager for users. These are explicit choices in `den.nix`, not a consequence of putting files under `users/`.

## Where to make a change

| Change | Where it belongs |
| --- | --- |
| A tool that follows Joe across machines | Add the feature to the `includes` in [`users/joe.nix`](../../../../modules/users/joe.nix). |
| Several features that travel together | Use a bundle. [`home-baseline`](../../../../modules/home/baseline.nix) includes CLI packages, Claude, and other home features. Lean hosts can choose individual aspects instead. |
| One machine’s hardware, service settings, or overrides | Add to the host’s named aspect. Elphael’s [`machine.nix`](../../../../modules/hosts/elphael/machine.nix), [`home.nix`](../../../../modules/hosts/elphael/home.nix), and `default.nix` merge by aspect name; there is no list of sibling files to maintain. |
| One feature on two platforms | Keep its class blocks together. [`nix-settings`](../../../../modules/nix/settings.nix) uses `os` for shared daemon settings and `nixos` for Linux-only channel and `nh` settings. `darwin` is for Mac system settings; `homeManager` is for the user environment. |
| An actual package or an input to patch | See the [package map](configuration.md#packages-and-settings). `customPackages` holds local recipes; overlays change dependencies in a package set. A package constructor need not be a flake package output. |

## Add an aspect or host

Define `den.aspects.<name>` in a module under `home/`, `system/`, `services/`, `ai/`, or `nix/` inside [`modules/`](../../../../modules/). Import any upstream option module inside the class that uses it. Then include the aspect on the intended host or user. A selected feature can set its upstream `enable` option; it does not need a second dotfiles enable switch. Platform guards still matter. For example, the [vLLM aspect](../../../../modules/ai/vllm/default.nix) installs the ROCm application when selected; the GPU hosts currently leave it out.

For a new host, follow the entity and `includes` in [Elphael](../../../../modules/hosts/elphael/default.nix) or [Torrent](../../../../modules/hosts/torrent/default.nix). Keep generated hardware and disk modules behind underscore-prefixed paths and import them from the host. Declare the secrets the host may decrypt there. Keep the flake output name distinct from the machine’s login hostname when they differ. In this `jj` checkout, `jj status` shows whether a new module is tracked and visible to the Git-backed flake.

Capture flake inputs in the outer module rather than passing all of them through `specialArgs`. Inner class modules can use those bindings. [Home Manager settings](../../../../modules/home/hm-settings.nix) use the host package set and forward `customPackages`. Module arguments for package values cannot select `imports`: the module system resolves imports first. For host overrides, normal Nix module priorities apply. In particular, plain list definitions merge; a plain definition overrides a list defined with `mkDefault`.

## Evaluation and build boundaries

Put feature checks in `checks.nix` next to the feature’s `default.nix`. Keep test helpers in `_lib/` so `import-tree` skips them. Use [`modules/flake/checks/`](../../../../modules/flake/checks/) for checks that span features or hosts and have no single owner.

`perSystem` is for platform-specific flake outputs such as packages and checks. Den entities describe managed hosts and users. The [microVM generator](../../../../modules/_data/microvm/module-gen.py) produces separate guest flakes outside that graph. A helper used by those flakes must remain independently importable.

The [dynamic-derivations aspect](../../../../modules/nix/dynamic-derivations.nix) opts builders into the Nix features used by `drowse` for evaluation at build time. Remote builders need those features to perform such builds; downloading an already-built output does not. A simpler fix can avoid import-from-derivation altogether: [mkWindowsApp](../../../../modules/flake/_pkgs/mkwindowsapp/default.nix) sources its generated file map in the runtime script instead of reading the built file during evaluation.

To check feature selection and host/user routing without switching a host:

```fish
nix build --no-link .#checks.x86_64-linux.aspect-selection .#checks.x86_64-linux.den-user-host-content
```

These checks cover selection and routing, not every host closure. See [build and update commands](configuration.md#build-and-update-commands) for the difference between evaluating a target, building it, and activating it.
