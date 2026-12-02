{ inputs, ... }:
let
  inherit (inputs) dotfiles-secrets;
  caches = import ../../_lib/ci-caches.nix inputs;
  keys = import "${dotfiles-secrets}/keys.nix";
  domains = import "${dotfiles-secrets}/domains.nix";
  githubConfig = "${dotfiles-secrets}/hydra-github-nix.conf.age";
  managedGitHubConfig = builtins.pathExists githubConfig;
in
{
  den.aspects.erdtree.nixos =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      pg = config.services.postgresql;
      pgPort = 5432;
      features = [
        "nixos-test"
        "benchmark"
        "big-parallel"
        "kvm"
        "recursive-nix"
      ];
      loopback = "127.0.0.1";
      tokenReader = builtins.readFile ./_hydra/github-token.sh;
    in
    {
      # Keep the existing cache signing identity and the pre-authorized ARM
      # builder identity across the cutover. Neither key goes into the store.
      age.secrets = {
        hydra-cache-signing-key = {
          file = "${dotfiles-secrets}/garnix-cache-priv-key.age";
          owner = "hydra-www";
        };
        hydra-arm-builder-key = {
          file = "${dotfiles-secrets}/garnix-remote-builder-ssh.age";
          owner = "hydra-queue-runner";
        };
        hydra-github-nix-config = lib.mkIf managedGitHubConfig {
          file = githubConfig;
          owner = "hydra";
          mode = "0400";
        };
      };

      services.hydra = {
        enable = true;
        inherit (caches) hydraURL;
        # Keep the same Unix socket, but spell the port in the query so Hydra
        # doesn't treat this as its default URL and try to create the DB itself.
        dbUrl = "postgres://hydra@%2Frun%2Fpostgresql/hydra?port=${toString pgPort}";
        listenHost = loopback;
        notificationSender = "hydra@erdtree";
        useSubstitutes = true;
        minimumDiskFree = 40;
        minimumDiskFreeEvaluator = 25;
        extraConfig = ''
          binary_cache_secret_key_file = ${config.age.secrets.hydra-cache-signing-key.path}
        '';
      };
      # Keep the existing PG18 data directory and provision a separate Hydra DB.
      services.postgresql = {
        enable = true;
        package = pkgs.postgresql_18;
        enableTCPIP = false;
        settings.port = pgPort;
        ensureDatabases = [ "hydra" ];
        ensureUsers = [
          {
            name = "hydra";
            ensureDBOwnership = true;
          }
        ];
        identMap = ''
          hydra hydra hydra
          hydra hydra-queue-runner hydra
          hydra hydra-www hydra
          hydra root hydra
        '';
        authentication = ''
          local hydra hydra peer map=hydra
        '';
      };
      systemd.services = {
        hydra-init = {
          requires = [ "postgresql.target" ];
          after = [ "postgresql.target" ];
          preStart = lib.mkAfter ''
            runuser -u ${pg.superUser} -- ${pg.package}/bin/psql \
              -X -v ON_ERROR_STOP=1 -p ${toString pg.settings.port} -d hydra \
              -c 'CREATE EXTENSION IF NOT EXISTS pg_trgm'
          '';
        };
        hydra-tailnet = caches.serve {
          inherit config;
          backend = "http://${loopback}:${toString config.services.hydra.port}";
          port = caches.hydraPort;
          unit = "hydra-server";
        };

        # Hydra uses Nix for flake inputs and Git for declarative project specs.
        # The evaluator reads the credential, but the queue runner and builders do not.
        hydra-evaluator = {
          restartTriggers = lib.optional managedGitHubConfig githubConfig;
          environment = {
            # Keep existing hand-provisioned credentials until the encrypted file is pinned.
            NIX_USER_CONF_FILES =
              if managedGitHubConfig then
                config.age.secrets.hydra-github-nix-config.path
              else
                "/var/lib/hydra/github-nix.conf";
            GIT_TERMINAL_PROMPT = "0";
            GIT_CONFIG_GLOBAL = pkgs.writeText "hydra-evaluator-gitconfig" ''
              [credential "https://github.com"]
                helper =
                helper = ${
                  pkgs.writeShellScript "hydra-github-credential" (
                    tokenReader + builtins.readFile ./_hydra/github-credential.sh
                  )
                }
            '';
          };
        };
        hydra-notify = lib.mkIf managedGitHubConfig {
          restartTriggers = [ githubConfig ];
          environment.HYDRA_CONFIG = lib.mkForce "/run/hydra-github-status/hydra.conf";
          serviceConfig = {
            # Upstream shares the queue runner's UID. Keep the PAT off that account.
            User = lib.mkForce "hydra";
            RuntimeDirectory = "hydra-github-status";
            RuntimeDirectoryMode = "0700";
            LoadCredential = "github-nix.conf:${config.age.secrets.hydra-github-nix-config.path}";
          };
          preStart = ''
            ${tokenReader}
            if ! token=$(read_github_token "$CREDENTIALS_DIRECTORY/github-nix.conf"); then
              echo 'Hydra GitHub status: no GitHub token in credential file' >&2
              exit 1
            fi
            umask 077
            {
              cat /var/lib/hydra/hydra.conf
              cat <<'EOF'

            <githubstatus>
              jobs = dotfiles:main:[^:]+
              useShortContext = 1
              excludeBuildFromContext = 1
            EOF
              printf '  authorization = Bearer %s\n' "$token"
              printf '</githubstatus>\n'
            } > "$HYDRA_CONFIG"
          '';
        };
        hydra-queue-runner = {
          restartTriggers = [ config.age.secrets.attic-netrc.file ];
          serviceConfig.LoadCredential = "celler-netrc:${caches.cellerNetrc}";
          environment.NIX_CONFIG = ''
            netrc-file = /run/credentials/hydra-queue-runner.service/celler-netrc
          '';
        };

        # Keep encrypted-root writes and build memory from starving other work.
        nix-daemon.serviceConfig = {
          CPUQuota = "2000%";
          IOWriteBandwidthMax = "/dev/mapper/cryptroot 41943040";
          MemoryHigh = "115G";
          MemoryMax = "125G";
        };
      };
      nix.settings = {
        allowed-uris = domains.hydraAllowedUris;
        system-features = features;
        cores = 4;
      };
      nix.buildMachines = [
        {
          hostName = "localhost";
          system = "x86_64-linux";
          protocol = null;
          maxJobs = 6;
          supportedFeatures = features;
        }
        {
          hostName = caches.armBuilder;
          system = "aarch64-linux";
          # Hydra uses the legacy nix-store --serve protocol for remote builds.
          protocol = "ssh";
          sshUser = "nix-ssh";
          sshKey = config.age.secrets.hydra-arm-builder-key.path;
          maxJobs = 1;
          supportedFeatures = [ "big-parallel" ];
        }
      ];
      programs.ssh.knownHosts.${caches.armBuilder}.publicKey = keys.farum-azula;

    };
}
