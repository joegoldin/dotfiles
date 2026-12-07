# torrent (aarch64-darwin). Aspect content lives in the sibling
# files (system.nix, mac-system.nix, apps.nix, homebrew.nix,
# mac-app-util.nix, home.nix).
#
# den's stock darwin builder expects inputs.darwin; our input is named
# nix-darwin, so instantiate is set explicitly.
{ inputs, den, ... }:
let
  meta = import ../../_lib/meta.nix;
in
{
  den.hosts.aarch64-darwin.torrent = {
    users.${meta.username} = { };
    instantiate = inputs.nix-darwin.lib.darwinSystem;
  };

  den.aspects.torrent = {
    includes = [
      den.aspects.rex-listed
      den.aspects.nix-settings
      den.aspects.binary-caches
      den.aspects.celler-watch-store
      den.aspects.numtide-cache
      # home features (projected onto users via the host-aspects battery)
      den.aspects.home-baseline
      den.aspects.local-ssh
      den.aspects.gram
      den.aspects.zen
      den.aspects.workstation-packages
    ];

    darwin = {
      imports = [
        inputs.nix-index-database.darwinModules.default
        inputs.nix-homebrew.darwinModules.nix-homebrew
        inputs.virby.darwinModules.default
        ({ lib, ... }: {
          # Virby only advertises the native and Rosetta platforms by default.
          options.nix.buildMachines = lib.mkOption {
            apply = map (
              machine:
              if machine.hostName == "virby-vm" && machine.protocol == "ssh-ng" then
                machine // { systems = lib.unique (machine.systems ++ [ "i686-linux" ]); }
              else
                machine
            );
          };
        })
        inputs.agenix.darwinModules.default
      ];

      age.identityPaths = [ "/var/lib/agenix/identity" ];
      assertions = [
        {
          assertion = builtins.pathExists "${inputs.dotfiles-secrets}/ssh-passphrase-torrent.age";
          message = "Enroll torrent's SSH passphrase and include it in dotfiles-secrets before activation.";
        }
      ];
      age.secrets.ssh-key-passphrase = {
        file = "${inputs.dotfiles-secrets}/ssh-passphrase-torrent.age";
        mode = "0400";
        owner = meta.username;
      };
      age.secrets.attic-netrc = {
        file = "${inputs.dotfiles-secrets}/attic-netrc.age";
        mode = "0400";
        owner = meta.username;
      };
      age.secrets.gws-credentials = {
        file = "${inputs.dotfiles-secrets}/gws-credentials.age";
        mode = "0400";
        owner = meta.username;
      };
      age.secrets.kanary-notion-api-token = {
        file = "${inputs.dotfiles-secrets}/kanary-notion-api-token.age";
        mode = "0400";
        owner = meta.username;
      };
      # Provider keys for pi (modules/ai/pi.nix). agenix-darwin decrypts to
      # /run/agenix/<name> exactly as on NixOS, so the home-manager aspect
      # needs no per-platform path handling.
      age.secrets.anthropic_api_key = {
        file = "${inputs.dotfiles-secrets}/anthropic_api_key.age";
        mode = "0400";
        owner = meta.username;
      };
      age.secrets.openai_api_key = {
        file = "${inputs.dotfiles-secrets}/openai_api_key.age";
        mode = "0400";
        owner = meta.username;
      };
      age.secrets.cerebras_api_key = {
        file = "${inputs.dotfiles-secrets}/cerebras_api_key.age";
        mode = "0400";
        owner = meta.username;
      };
      age.secrets.openrouter_api_key = {
        file = "${inputs.dotfiles-secrets}/openrouter_api_key.age";
        mode = "0400";
        owner = meta.username;
      };
      age.secrets.attic-token = {
        file = "${inputs.dotfiles-secrets}/attic.token.age";
        mode = "0400";
        owner = meta.username;
      };
      age.secrets.wakapi_api_key = {
        file = "${inputs.dotfiles-secrets}/wakapi_api_key.age";
        mode = "0400";
      };
      age.secrets.atuin_key = {
        file = "${inputs.dotfiles-secrets}/atuin_key.age";
        mode = "0400";
        owner = meta.username;
      };
      # Bearer token for the self-hosted Atuin AI server (siofra); the atuin
      # wrapper in modules/home/atuin.nix exports it as ai.api_token.
      age.secrets.atuin_ai_api_token = {
        file = "${inputs.dotfiles-secrets}/atuin_ai_api_token.age";
        mode = "0400";
        owner = meta.username;
      };
      age.secrets.deepgram_api_key = {
        file = "${inputs.dotfiles-secrets}/deepgram_api_key.age";
        mode = "0400";
        owner = meta.username;
      };
      age.secrets.pixeldrain_api_key = {
        file = "${inputs.dotfiles-secrets}/pixeldrain_api_key.age";
        mode = "0400";
        owner = meta.username;
      };
      age.secrets.elevenlabs_api_key = {
        file = "${inputs.dotfiles-secrets}/elevenlabs_api_key.age";
        mode = "0400";
        owner = meta.username;
      };
      # Authentik API token for the garnix authentik-provision helper. Read via
      # `authentik-provision --token-file /run/agenix/authentik-api-token`.
      age.secrets.authentik-api-token = {
        file = "${inputs.dotfiles-secrets}/authentik-api-token.age";
        mode = "0400";
        owner = meta.username;
      };

      # vfkit-based Linux builder. The stock nix.linux-builder is kept off;
      # it was only used to bootstrap this rebuild (it builds virby's VM
      # image, then virby takes over as the aarch64-/x86_64-linux builder).
      nix.linux-builder.enable = false;
      services.virby = {
        enable = true;
        # Start the VM on demand and power it down after idle (parity with
        # the old rosetta-builder onDemand setup).
        onDemand.enable = true;
        # Rosetta handles 64-bit x86; QEMU handles 32-bit x86 in the guest.
        rosetta = true;
        extraConfig =
          { lib, ... }:
          {
            boot.binfmt.emulatedSystems = [ "i686-linux" ];
            # i686 Linux binaries use EM_386 (0x03), not the default 0x06.
            boot.binfmt.registrations.i686-linux.magicOrExtension =
              lib.mkForce ''\x7fELF\x01\x01\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00\x02\x00\x03\x00'';
          };
        # 8 build jobs (maxJobs = cores) on the default 6GiB thrash/OOM on heavy
        # aarch64 builds (GTK, Zig). This Mac has 24GiB and virby is on-demand,
        # so give it more headroom (~1.25GiB/job).
        memory = "10GiB";
      };
    };
  };
}
