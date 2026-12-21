_: {
  den.aspects.devenv.homeManager =
    { pkgs, lib, ... }:
    let
      inherit (pkgs.unstable) devenv;
    in
    {
      home.packages = [ devenv ];

      # Keep auto-reload and build output, but give the shell the bottom row.
      xdg.configFile."devenv/config.yaml".text = ''
        version: 1
        tui:
          ${lib.optionalString (lib.versionAtLeast devenv.version "2.4.1") "emoji: false"}
          statusline:
            enabled: false
      '';

      # Not all Nix profiles expose devenv's Fish startup snippet.
      programs.fish.interactiveShellInit = ''
        if command -sq devenv; and not functions -q _devenv_hook
            devenv hook fish | source
        end
      '';
    };
}
