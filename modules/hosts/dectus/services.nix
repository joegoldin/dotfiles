# Caddy reverse proxy and fail2ban jails for dectus.
{ inputs, lib, ... }:
let
  domains = import "${inputs.dotfiles-secrets}/domains.nix";
  zone = lib.removePrefix "watch." domains.jellyfinDomain;
  # The probe needs a proxied DNS record, but not a working origin.
  maintenanceProbe = "https://test.${zone}/";
  maintenanceUrl = "https://maintenance.${zone}/";
  # Avoid the old DynamicUser symlink into root-only /run/private on upgrade.
  maintenanceDirectory = "dectus-maintenance-state";
  maintenanceRoot = "/run/${maintenanceDirectory}";
in
{
  den.aspects.dectus.nixos = { pkgs, ... }: {
    services.caddy = {
      enable = true;

      virtualHosts."${domains.jellyfinDomain}".extraConfig = ''
        log {
          output file /var/log/caddy/jellyfin-access.log
          format json
        }
        @maintenance file {
          root ${maintenanceRoot}
          try_files /enabled
        }
        redir @maintenance ${maintenanceUrl} 302

        reverse_proxy http://${domains.roundtableTailscale}:8096 {
          header_up X-Real-IP {remote_host}
          header_up X-Forwarded-Proto {scheme}
        }
      '';

      virtualHosts."${domains.jellyseerrDomain}".extraConfig = ''
        log {
          output file /var/log/caddy/jellyseerr-access.log
          format json
        }
        reverse_proxy http://${domains.roundtableTailscale}:5055
      '';
    };

    users.groups.dectus-maintenance = { };
    users.users.dectus-maintenance = {
      isSystemUser = true;
      group = "dectus-maintenance";
    };

    systemd = {
      services.dectus-maintenance = {
        description = "Mirror the Cloudflare maintenance redirect for Jellyfin";
        serviceConfig = {
          Type = "oneshot";
          User = "dectus-maintenance";
          Group = "dectus-maintenance";
          RuntimeDirectoryMode = "0755";
          RuntimeDirectory = maintenanceDirectory;
          # Caddy needs the result after the oneshot exits.
          RuntimeDirectoryPreserve = "yes";
          TimeoutStartSec = "10s";
        };
        script = ''
          # Don't follow the redirect: only the exact maintenance response counts.
          if response=$(${lib.getExe pkgs.curl} --disable --silent --show-error --head \
            --connect-timeout 3 --max-time 5 --output /dev/null \
            --write-out '%{http_code} %header{location}' ${lib.escapeShellArg maintenanceProbe}) \
            && [ "$response" = ${lib.escapeShellArg "302 ${maintenanceUrl}"} ]; then
            touch "$RUNTIME_DIRECTORY/enabled"
          else
            rm -f "$RUNTIME_DIRECTORY/enabled"
          fi
        '';
      };

      timers.dectus-maintenance = {
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnActiveSec = "1s";
          OnUnitActiveSec = "30s";
          AccuracySec = "1s";
        };
      };

      tmpfiles.rules = [
        "d /var/log/caddy 0755 caddy caddy -"
      ];
    };

    services.fail2ban = {
      enable = true;
      bantime = "1h";
      bantime-increment = {
        enable = true;
        maxtime = "24h";
      };
      jails.jellyfin-auth.settings = {
        enabled = true;
        filter = "jellyfin-auth";
        backend = "auto";
        logpath = "/var/log/caddy/jellyfin-access.log";
        maxretry = 10;
        findtime = 600;
        bantime = 3600;
      };
      jails.jellyseerr-auth.settings = {
        enabled = true;
        filter = "jellyseerr-auth";
        backend = "auto";
        logpath = "/var/log/caddy/jellyseerr-access.log";
        maxretry = 10;
        findtime = 600;
        bantime = 3600;
      };
    };

    environment.etc."fail2ban/filter.d/jellyfin-auth.conf".text = ''
      [Definition]
      failregex = ^.*"client_ip":"<HOST>".*"uri":"/Users/AuthenticateByName".*"status":401.*$
      ignoreregex =
    '';

    # Jellyseerr auth endpoints: /api/v1/auth/local (username+pw),
    # /api/v1/auth/plex, /api/v1/auth/jellyfin. 401/403 indicates failure.
    environment.etc."fail2ban/filter.d/jellyseerr-auth.conf".text = ''
      [Definition]
      failregex = ^.*"client_ip":"<HOST>".*"uri":"/api/v1/auth/(local|plex|jellyfin)".*"status":(401|403).*$
      ignoreregex =
    '';
  };
}
