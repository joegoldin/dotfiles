# Atuin shell history and Threads, synced against the self-hosted server.
{ inputs, ... }:
let
  domains = import "${inputs.dotfiles-secrets}/domains.nix";
in
{
  den.aspects.atuin.homeManager =
    {
      lib,
      pkgs,
      ...
    }:
    {
      programs.atuin = {
        enable = true;
        package = pkgs.unstable.atuin;
        enableFishIntegration = true;
        enableBashIntegration = true;
        daemon.enable = true;
        # Migrate the regular config file installed by the old activation hook.
        forceOverwriteSettings = true;
        settings = {
          # The daemon watches Pi's JSONL sessions directly; no Pi hook is
          # needed for Threads. Its optional shell-history hook is separate.
          daemon.autostart = false;
          threads.capture = true;
          auto_sync = true;
          sync_frequency = "5m";
          sync_address = "https://${domains.atuinDomain}";
          search_mode = "fuzzy";
          enter_accept = true;
          inline_height = 20;
          filter_mode = "session-preload";
          filter_mode_shell_up_key_binding = "session-preload";
          accept_with_backspace = true;
          accept_past_line_start = true;
          command_chaining = true;
        };
      };

      # Home Manager generates `atuin init fish` without the live Threads settings.
      programs.fish.interactiveShellInit = lib.mkAfter ''
        bind ctrl-t _atuin_ai_resume
        bind -M insert ctrl-t _atuin_ai_resume
      '';

      # Symlink atuin's encryption key from agenix so it stays in sync across hosts.
      # Skips on hosts that don't manage atuin_key via agenix.
      home.activation.linkAtuinKey = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        AGENIX_KEY=/run/agenix/atuin_key
        TARGET="$HOME/.local/share/atuin/key"
        if [ -e "$AGENIX_KEY" ]; then
          mkdir -p "$(dirname "$TARGET")"
          if [ -e "$TARGET" ] && [ ! -L "$TARGET" ]; then
            backup="$TARGET.pre-agenix-$(date +%s)"
            echo "Backing up existing atuin key to $backup"
            mv "$TARGET" "$backup"
          fi
          ln -sfn "$AGENIX_KEY" "$TARGET"
        fi
      '';

    };
}
