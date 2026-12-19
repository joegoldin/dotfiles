# Linux GUI only. Server lifetime belongs to the existing shared Rex aspect.
{ inputs, ... }:
{
  den.aspects.rex-linux.homeManager =
    {
      lib,
      pkgs,
      ...
    }:
    let
      system = pkgs.stdenv.hostPlatform.system;
      rune = inputs.rex-rune;
      runePkgs = rune.inputs.nixpkgs.legacyPackages.${system};
      package = runePkgs.callPackage ./_lib/rune-package.nix { } rune.packages.${system}.default;
      ghostty = (import ../ghostty/_settings.nix { inherit lib; }).baseSettings;
    in
    lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
      # Keep the client's own compiler/dependency pins, not the host nixpkgs.
      home.packages = [ package ];
      # The upstream default font need not be installed on this machine.
      # Match the upstream desktop ID so pinned launchers group with its windows.
      xdg.desktopEntries."dev.shuv.rex-rune" = {
        name = "Rex Rune";
        genericName = "Terminal Workspace";
        exec = "${lib.getExe package} --font \"${ghostty.font-family}\"";
        icon = "dev.shuv.rex-rune";
        terminal = false;
        categories = [
          "System"
          "TerminalEmulator"
        ];
        settings.StartupWMClass = "dev.shuv.rex-rune";
      };
    };
}
