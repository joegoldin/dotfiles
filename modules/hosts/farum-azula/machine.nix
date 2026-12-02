# Edit this configuration file to define what should be installed on
# your system. Help is available in the configuration.nix(5) man page, on
# https://search.nixos.org/options and in the NixOS manual (`nixos-help`).
{ inputs, ... }:
let
  meta = import ../../_lib/meta.nix;
  keys = import "${inputs.dotfiles-secrets}/keys.nix";
  inherit (meta) username;
in
{
  den.aspects.farum-azula.nixos =
    {
      config,
      lib,
      ...
    }:
    {
      assertions = [
        {
          assertion = !(lib.elem 9100 config.networking.firewall.allowedTCPPorts);
          message = "farum-azula node-exporter must not be globally exposed through allowedTCPPorts";
        }
      ];

      users.users.root.openssh.authorizedKeys.keys = [
        keys.${username}
      ];

      # Set your time zone.
      time.timeZone = "America/Los_Angeles";

      services.tailscale = {
        enable = true;
        useRoutingFeatures = "server";
      };

      # Keep builder metrics available on the tailnet only.
      services.prometheus.exporters.node = {
        enable = true;
        listenAddress = "0.0.0.0";
        port = 9100;
        enabledCollectors = [ "systemd" ];
      };

      networking.firewall = {
        # The bastion trusts its tailnet independently of any container services.
        enable = true;
        trustedInterfaces = [ "tailscale0" ];
      };

      # Independent service-boundary filtering protects the exporter even if
      # the host firewall is later broadened. tailscale0 is already a trusted
      # firewall interface; this CIDR admits every Tailscale IPv4 peer.
      systemd.services.prometheus-node-exporter.serviceConfig = {
        IPAddressDeny = "any";
        IPAddressAllow = [
          "localhost"
          "100.64.0.0/10"
        ];
      };

      programs.ssh.startAgent = true;

      # Passwordless sudo for wheel — so remote `just build-to-farum-azula` runs
      # non-interactively, like the other servers.
      security.sudo.wheelNeedsPassword = false;

      boot.initrd.availableKernelModules = [
        "virtio_net"
        "virtio_pci"
      ];
      boot.kernelParams = [ "ip=dhcp" ]; # bring up networking in the initrd

      # 8 GiB swap as a file on the (encrypted) root.
      swapDevices = [
        {
          device = "/swapfile";
          size = 8 * 1024;
        }
      ];

      # This option defines the first version of NixOS you have installed on this particular machine,
      # and is used to maintain compatibility with application data (e.g. databases) created on older NixOS versions.
      #
      # Most users should NEVER change this value after the initial install, for any reason,
      # even if you've upgraded your system to a new NixOS release.
      #
      # This value does NOT affect the Nixpkgs version your packages and OS are pulled from,
      # so changing it will NOT upgrade your system - see https://nixos.org/manual/nixos/stable/#sec-upgrading for how
      # to actually do that.
      #
      # This value being lower than the current NixOS release does NOT mean your system is
      # out of date, out of support, or vulnerable.
      #
      # Do NOT change this value unless you have manually inspected all the changes it would make to your configuration,
      # and migrated your data accordingly.
      #
      # For more information, see `man configuration.nix` or https://nixos.org/manual/nixos/stable/options#opt-system.stateVersion .
      # Fresh install off the nixos-26.05 flake — never change after install.
      system.stateVersion = lib.mkForce "26.05";
    };
}
