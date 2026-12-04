_: {
  den.aspects.ghostty.homeManager =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    let
      ghosttySettings = import ./_settings.nix { inherit lib; };
    in
    lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
      home.sessionVariables.TERMINAL = "${config.programs.ghostty.package}/bin/ghostty";

      programs.ghostty = {
        enable = true;
        package = pkgs.unstable.ghostty;
        enableBashIntegration = true;
        enableFishIntegration = true;
        enableZshIntegration = false;
        settings = ghosttySettings.baseSettings;
      };
    };
}
