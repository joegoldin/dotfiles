# Machine-specific config: root ssh key, timezone, static LAN IP, tailscale,
# docker, AMD microcode/firmware.
{ inputs, ... }:
let
  meta = import ../../_lib/meta.nix;
  keys = import "${inputs.dotfiles-secrets}/keys.nix";
  username = meta.username;
in
{
  den.aspects.melina.nixos =
    { lib, ... }:
    {
      users.users.root.openssh.authorizedKeys.keys = [
        keys.${username}
      ];

      users.users.${meta.username}.extraGroups = [
        "docker"
        "wheel"
      ];

      time.timeZone = "America/Los_Angeles";

      # AMD Ryzen: CPU microcode + redistributable firmware (Radeon iGPU, etc.)
      hardware.enableRedistributableFirmware = true;
      hardware.cpu.amd.updateMicrocode = true;

      # BlueZ on the host — Home Assistant's Bluetooth integration talks to it
      # over the /run/dbus mount (the box was running BT on Ubuntu).
      hardware.bluetooth.enable = true;

      # Static LAN IP (the box was DHCP→192.168.0.236; pin it so Home Assistant
      # integrations that reference the IP keep working). Confirm the interface
      # name is enp1s0 after install (Intel I225-V) and adjust if it differs.
      networking = {
        useDHCP = lib.mkForce false;
        interfaces.enp1s0.ipv4.addresses = [
          {
            address = "192.168.0.236";
            prefixLength = 24;
          }
        ];
        defaultGateway = "192.168.0.1";
        nameservers = [
          "192.168.0.1"
          "1.1.1.1"
        ];
      };

      # mDNS so `melina.local` resolves from other hosts on the LAN (HA's UI,
      # etc.) — melina's static IP means the router never offers it as a DHCP
      # hostname, and without a responder nothing answers mDNS queries even
      # though 5353/udp is open (see containers.nix). Same publish-only
      # pattern as scarab/net.nix.
      services.avahi = {
        enable = true;
        openFirewall = true;
        settings.publish = {
          disable-publishing = false;
          publish-addresses = true;
          publish-workstation = true;
        };
      };

      services.tailscale = {
        enable = true;
        # Keep client routing and enable forwarding for exit-node traffic.
        useRoutingFeatures = "both";
        # Tailscale SSH answers :22 on the tailnet (auth via tailnet ACLs, not
        # sshd); regular key-based sshd listens on :222 (system.nix). Applied
        # via `tailscale set` on every start, so it survives the manual
        # `tailscale up` login.
        extraSetFlags = [
          "--ssh"
          "--advertise-exit-node"
        ];
      };

      programs.ssh.startAgent = true;

      # Passwordless sudo for wheel — joe is key-only (no password), and
      # `just build-to-melina` needs non-interactive sudo.
      security.sudo.wheelNeedsPassword = false;

      virtualisation.docker.enable = true;
      users.extraGroups.docker.members = [ "${username}" ];

      boot.initrd.availableKernelModules = [
        "igc"
        "nvme"
      ];
      boot.kernelParams = [ "ip=dhcp" ];

      # 16 GiB swap as a file on the (encrypted) root.
      swapDevices = [
        {
          device = "/swapfile";
          size = 16 * 1024;
        }
      ];

      # First NixOS release installed on this machine (fresh install off the
      # nixos-26.05 flake). Never change after install — see the NixOS manual.
      system.stateVersion = lib.mkForce "26.05";
    };
}
