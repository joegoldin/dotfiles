# Match the shared Ghostty font and manage two native global shortcuts.
# Other Rex app preferences remain user-owned.
{
  den.aspects.rex.homeManager =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      ghostty = (import ../ghostty/_settings.nix { inherit lib; }).baseSettings;
      appRex = (import ./_lib/darwin-app.nix).cli;
    in
    lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
      targets.darwin.defaults."com.superlogical.rex" = {
        "Workspace.terminalFontName" = ghostty.font-family;
        "Workspace.terminalFontPointSize" = 13.0;
        "Workspace.terminalCopyOnSelect" = ghostty.copy-on-select;
        "Workspace.terminalStartupCommand" = "/etc/profiles/per-user/joe/bin/fish";
        "Workspace.terminalUseThemePalette" = true;
        "Workspace.experiments.isQuickTerminalEnabled" = true;
      };
      xdg.configFile."rex/themes/Gruvbox Dark Hard".source = ./_lib/gruvbox-dark-hard;
      home.activation = {
        # Restore native shortcuts, including on Macs with our old Ctrl+Shift overrides.
        rexClipboardShortcuts = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
          run /usr/bin/defaults write com.superlogical.rex NSUserKeyEquivalents \
            -dict-add Copy '@c' Paste '@v'
        '';
        rexGlobalShortcuts = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
          run ${pkgs.python3}/bin/python3 ${./_lib/merge-mac-shortcuts.py} \
            ${lib.escapeShellArg "${config.home.homeDirectory}/Library/Application Support/com.superlogical.rex/Shortcuts/shortcuts.json"}
        '';
        rexTheme = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
          run ${pkgs.python3}/bin/python3 ${./_lib/import-theme.py} \
            ${lib.escapeShellArg appRex} \
            ${lib.escapeShellArg "${config.xdg.configHome}/rex/themes/Gruvbox Dark Hard"} \
            ${lib.escapeShellArg "${config.xdg.stateHome}/rex/dotfiles-theme.sha256"}
        '';
      };
    };
}
