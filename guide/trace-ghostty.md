# Trace a terminal setting

Start at the root of this checkout. You will find which Ghostty package a Linux host gets and where its terminal settings come from, without changing a host.

1. Open the [Ghostty module](../modules/home/ghostty/default.nix). Find `programs.ghostty.package`: it selects `pkgs.unstable.ghostty`.
2. Find `settings` in the same block. Its value is `ghosttySettings.baseSettings`. Follow the import near the top of the module into [`_settings.nix`](../modules/home/ghostty/_settings.nix).
3. Find `baseSettings` in that file. Pick one setting and trace it back: the settings file supplies the value, and the module assigns it to Ghostty. Back in the module, find `isLinux` to see where that assignment applies.

You have traced a package selection and its settings without evaluating the flake. For other applications, use the [package map](configuration-reference.md).
