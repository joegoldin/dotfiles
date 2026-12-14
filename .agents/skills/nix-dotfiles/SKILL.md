---
name: nix-dotfiles
description: Use when adding a host, placing a den aspect, or choosing a build target in this dotfiles checkout.
---

# Nix dotfiles

## How hosts share settings

A [host](../../../modules/hosts/) or [user](../../../modules/users/) selects features from [Den](https://github.com/denful/den) aspects. Put settings shared by several machines in the aspect that owns the feature. An aspect can supply both system and Home Manager settings.

`import-tree` loads the modules automatically. An underscore-prefixed file or directory is skipped; its owner imports it explicitly.

For a worked host evaluation, class routing, or adding an aspect, use the [module guide](references/composition.md).

## Trace a Ghostty setting

Open the [Ghostty module](../../../modules/home/ghostty/default.nix). The `isLinux` condition tells you which hosts get the settings. `programs.ghostty.package` selects `pkgs.unstable.ghostty`; `programs.ghostty.settings` takes its values from `ghosttySettings.baseSettings`. Follow the import to [`_settings.nix`](../../../modules/home/ghostty/_settings.nix) to find an individual value. No build or private input access is needed.

## Find packages and update commands

Use the [package map](references/configuration.md#packages-and-settings) to locate an app or package list. For updates, see the [command reference](references/configuration.md#build-and-update-commands): it covers the update preview, the closure scan, and what stops the update.

## Build before switching

Use the requested host as the build target, not the hostname of the workstation running the agent. On the configured target host, with access to the private inputs, run `just build` from the checkout. If the build fails, leave the running generation alone.

Use `just switch` to activate now, or `just boot` on NixOS to select the next boot generation. The `build-to-*` recipes activate on the remote host even when the build runs locally; they are not dry runs.
