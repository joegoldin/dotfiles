_: {
  den.aspects.shell-tools.homeManager = {
    programs = {
      # skim provides a single executable: sk.
      # Basically anywhere you would want to use grep, try sk instead.
      skim = {
        enable = true;
        enableFishIntegration = true;
        enableBashIntegration = true;
      };

      # Keep the file picker available when Atuin takes Ctrl+T for Threads.
      fish.interactiveShellInit = ''
        bind alt-t skim-file-widget
        bind -M insert alt-t skim-file-widget
      '';

      direnv = {
        enable = true;
        enableBashIntegration = true;
        nix-direnv.enable = true;
      };
    };
  };
}
