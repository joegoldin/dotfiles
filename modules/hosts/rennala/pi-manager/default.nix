# Dispatch-disabled acceptance deployment; native Pi and SSH remain host-managed.
{ inputs, den, ... }:
let
  meta = import ../../../_lib/meta.nix;
in
{
  den.aspects.rennala.includes = [ den.aspects.pi-manager ];
  den.aspects.rennala.nixos =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      user = meta.username;
      home = config.users.users.${user}.home;
      runtime = "/run/user/1000/pi-manager";
      credentials = "${runtime}/credentials";
      application = config.services.pi-manager.controller.package;
      pi =
        inputs.agent-skills.inputs.pi-nix.packages.${pkgs.stdenv.hostPlatform.system}.coding-agent-bolt;
      installedPi = config.home-manager.users.${user}.programs.pi.coding-agent.installedPackage;
      # Pi Manager accepts semver only. Verify the installed build's full identity
      # before returning its Pi version; forward all other calls to the same launcher.
      managerPi = pkgs.writeShellScriptBin "pi" ''
        set -eu
        if [[ $# == 1 && $1 == --version ]]; then
          actual="$(${lib.getExe installedPi} --version)"
          if [[ "$actual" != ${lib.escapeShellArg "${pi.version} (Pi-Bolt ${pi.boltVersion}, ${pi.platform}-jit, JIT on)"} ]]; then
            printf 'Unexpected Pi build: %s\n' "$actual" >&2
            exit 1
          fi
          printf '%s\n' ${lib.escapeShellArg pi.version}
        else
          exec ${lib.getExe installedPi} "$@"
        fi
      '';
      grant = {
        allowedOperations = [
          "state.get"
          "jobs.list"
          "jobs.get"
          "schedules.list"
          "schedules.get"
          "schedules.preview"
        ];
        allowedWorkspaces = [ "manager" ];
        allowedProfiles = [
          "cli"
          "desktop"
        ];
        allowedResources = [
          "cli"
          "desktop"
        ];
        approvedTemplateHashes = [ ];
        jobSubmissionPolicy = "configured_limits";
        maximumMutations = 8;
      };
      # The owner allowlist is injected from an owned agenix credential at runtime.
      template = (pkgs.formats.json { }).generate "pi-manager-controller-template.json" {
        version = 1;
        core = {
          version = 1;
          principal = "you";
          stateDirectory = "${home}/.local/state/pi-manager";
          runtimeDirectory = runtime;
          sessionDirectory = "${home}/.local/state/pi-manager/sessions";
          resultDirectory = "${home}/.local/state/pi-manager/results";
          encryptionKeyFile = "${credentials}/native-key";
          admission = {
            workspaceRoot = "${home}/pi-manager-workspaces";
            workspaces.manager = "manager";
            profiles = {
              cli.resources = [ "cli" ];
              desktop.resources = [ "desktop" ];
            };
            maxima = {
              workTokenBudget = 100000;
              maxActiveSeconds = 120;
              maxElapsedSeconds = 120;
              queuedJobs = 8;
            };
          };
          execution = {
            systemdRun = "${pkgs.systemd}/bin/systemd-run";
            systemctl = "${pkgs.systemd}/bin/systemctl";
            flock = "${pkgs.util-linux}/bin/flock";
            scopeLauncher = "${application}/lib/pi-manager-agent/dist/cli/exec-pi.js";
            memoryMaxBytes = 805306368;
            tasksMax = 128;
            cpuQuotaPercent = 50;
          };
          pi = {
            executable = lib.getExe managerPi;
            inherit (pi) version;
            # The installed profile can take more than ten seconds at the host's 50% CPU quota.
            startupTimeoutSeconds = 30;
            homeDirectory = home;
            searchPath = [
              "/etc/profiles/per-user/${user}/bin"
              "/run/current-system/sw/bin"
            ];
            xdgConfigHome = "${home}/.config";
            xdgCacheHome = "${home}/.cache";
            xdgDataHome = "${home}/.local/share";
            xdgRuntimeDirectory = "/run/user/1000";
          };
          limits = {
            active = 1;
            resident = 1;
          };
          worker = {
            maxFinalizationSeconds = 20;
            wrapUpTokenAllowance = 1024;
            inputTimeoutSeconds = 60;
            maxModelTurns = 50;
            inherit grant;
          };
          supervisor = {
            workspace = "manager";
            profile = "cli";
            workTokenBudget = 100000;
            maxActiveSeconds = 120;
            maxElapsedSeconds = 120;
            sources = {
              pwa = {
                kind = "pwa";
                revision = 1;
                inherit grant;
              };
            };
          };
          dispatchEnabled = false;
        };
        browser = {
          identity = {
            issuer = "https://auth.turnin.quest/";
            sourceId = "pwa";
            sessionKeyFile = "${credentials}/session-key";
          };
          listener = {
            # The old controller remains loopback-only until its state is migrated.
            publicOrigin = "https://127.0.0.1:8787";
            clientId = "pi-manager-agent";
            clientSecretFile = "${credentials}/oidc-secret";
            mfaAcrValues = [ ];
            listen = {
              host = "127.0.0.1";
              port = 8787;
            };
          };
        };
        desktop = config.services.pi-manager.desktop.applicationConfig;
        webhooks = { };
      };
      secretNames = [
        "pi-manager-authhero-client-secret"
        "pi-manager-native-key"
        "pi-manager-session-key"
        "pi-manager-browser-policy.json"
        "pi-manager-desktop-json-key"
        "pi-manager-desktop-vnc-password"
      ];
    in
    {
      system.build.pi-manager-controller-template = template;
      # Pi Manager checks for KDE's X11 session and uses X11 capture/input.
      # Keep its tested Plasma package set until it supports a current session.
      nixpkgs.overlays = [
        (_: prev: {
          kdePackages =
            prev.kdePackages
            // inputs.pi-manager-agent.inputs.nixpkgs.legacyPackages.${prev.stdenv.hostPlatform.system}.kdePackages;
        })
      ];
      # Union is a 26.11 theme plugin, not part of the pinned Plasma stack.
      environment.plasma6.excludePackages = [ pkgs.kdePackages.union ];
      users.users.${user}.uid = 1000;
      age.secrets = lib.genAttrs secretNames (name: {
        file = "${inputs.dotfiles-secrets}/${name}.age";
        owner = user;
        group = "users";
        mode = "0400";
      });
      services = {
        pi-manager = {
          controller = {
            enable = true;
            inherit user;
            mode = "desktop";
            configurationFile = "${runtime}/controller.json";
            credentials = {
              native-key = config.age.secrets.pi-manager-native-key.path;
              session-key = config.age.secrets.pi-manager-session-key.path;
              oidc-secret = config.age.secrets.pi-manager-authhero-client-secret.path;
              browser-policy = config.age.secrets."pi-manager-browser-policy.json".path;
            };
          };
          desktop = {
            enable = true;
            jsonKeyFile = config.age.secrets.pi-manager-desktop-json-key.path;
            vncPasswordFile = config.age.secrets.pi-manager-desktop-vnc-password.path;
          };
        };
      };
      systemd = {
        tmpfiles.rules = [
          "d ${home}/pi-manager-workspaces 0700 ${user} users -"
          "d ${home}/pi-manager-workspaces/manager 0700 ${user} users -"
        ];
        user.services.pi-manager-controller.serviceConfig = {
          ExecStartPre = lib.mkAfter [
            (lib.escapeShellArgs [
              "${pkgs.nodejs_24}/bin/node"
              "${./_render-pi-manager.mjs}"
              "${application}"
              "${template}"
              "${credentials}/browser-policy"
              "${runtime}/controller.json"
            ])
          ];
          MemoryMax = "384M";
          TasksMax = 128;
          CPUQuota = "50%";
        };
        services = {
          pi-manager-guacamole.serviceConfig.MemoryMax = "512M";
          pi-manager-guacd.serviceConfig.MemoryMax = "128M";
        };
      };
      assertions = [
        {
          assertion = config.home-manager.users.${user}.programs.pi.coding-agent.enable;
          message = "Rennala Pi Manager requires the normal Nix-managed Pi profile.";
        }
      ];
    };
}
