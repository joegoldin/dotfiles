# Base system config (lanzaboote, desktop services, udev rules);
# nix/nixpkgs settings come from den.aspects.nix-settings (job caps below);
# OS account from den.aspects.joe.
{ inputs, ... }:
let
  meta = import ../../_lib/meta.nix;
in
{
  den.aspects.elphael.nixos =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      streamcontroller-rules = pkgs.writeTextFile {
        name = "99-streamcontroller-osplugin.rules";
        text = ''
          KERNEL=="uinput", SUBSYSTEM=="misc", OPTIONS+="static_node=uinput", TAG+="uaccess", GROUP="input", MODE="0660"
        '';
        destination = "/etc/udev/rules.d/99-streamcontroller-osplugin.rules";
      };
      # Priority 59 to run before systemd's default rules (systemd/systemd#39056)
      vial-rules = pkgs.writeTextFile {
        name = "59-vial.rules";
        text = ''
          KERNEL=="hidraw*", SUBSYSTEM=="hidraw", ATTRS{serial}=="*vial:f64c2b3c*", MODE="0660", GROUP="users", TAG+="uaccess", TAG+="udev-acl"
        '';
        destination = "/etc/udev/rules.d/59-vial.rules";
      };
    in
    {
      nixpkgs = {
        hostPlatform = lib.mkDefault "x86_64-linux";
        overlays = [ inputs.nix-cachyos-kernel.overlays.default ];
      };

      # Lanzaboote replaces systemd-boot for secure boot
      boot = {
        kernelPackages = pkgs.cachyosKernels.linuxPackages-cachyos-rt-bore;
        loader = {
          systemd-boot.enable = lib.mkForce false;
          efi.canTouchEfiVariables = true;
        };
        lanzaboote = {
          enable = true;
          pkiBundle = "/var/lib/sbctl";
        };
        # Disable deep NVMe power states. The Corsair MP600 PRO LPX (Phison E18)
        # backing /mnt/data1 was hitting write I/O timeouts when waking from
        # APST low-power states, causing filesystem stalls. SMART is clean;
        # this is a known firmware/power-state interaction.
        kernelParams = [ "nvme_core.default_ps_max_latency_us=0" ];
      };

      # Enable aarch64 cross-compilation via QEMU
      boot.binfmt.emulatedSystems = [ "aarch64-linux" ];

      # Desktop nix tuning (deltas from den.aspects.nix-settings)
      nix.settings = {
        builders-use-substitutes = true;
        # Default: 2 jobs × 4 threads = 8 max threads. machine.nix raises this.
        max-jobs = lib.mkDefault 2;
        cores = lib.mkDefault 4;
      };

      time.timeZone = "America/Los_Angeles";

      networking.networkmanager = {
        enable = true;
        # Ethernet handles networking; don't let saved Wi-Fi profiles reclaim the AX211.
        unmanaged = [ "interface-name:wlo1" ];
      };
      services.owly.settings.station = "wlo1";
      # NetworkManager remembers that Wi-Fi was switched off before Owly was installed.
      systemd.services.owly-radio.serviceConfig.ExecStartPre =
        "${config.networking.networkmanager.package}/bin/nmcli radio wifi on";

      networking.firewall = {
        allowedTCPPorts = [ 53317 ];
        allowedUDPPorts = [ 53317 ];
      };

      users.users.${meta.username}.extraGroups = [
        "audio"
        "video"
        "docker"
        "input"
        # Serial device access (/dev/ttyACM*, /dev/ttyUSB*) for PlatformIO/esptool
        "dialout"
      ];

      programs = {
        zsh.enable = true;
        fish.enable = true;
        _1password.enable = true;
        _1password-gui = {
          enable = true;
          # Certain features, including CLI integration and system authentication support,
          # require enabling PolKit integration on some desktop environments (e.g. Plasma).
          polkitPolicyOwners = [ meta.username ];
        };
        nix-ld.enable = true;
      };

      environment.systemPackages = with pkgs; [
        inputs.agenix.packages.${pkgs.stdenv.hostPlatform.system}.default
        git
        unstable.sbctl
        wget
      ];

      services.openssh = {
        enable = true;
        settings = {
          # Opinionated: forbid root login through SSH.
          PermitRootLogin = "no";
          # Opinionated: use keys only.
          PasswordAuthentication = false;
        };
      };

      services.locate = {
        enable = true;
      };

      # Periodic TRIM for all SSDs (weekly).
      services.fstrim.enable = true;

      services.tailscale = {
        enable = true;
        package = pkgs.unstable.tailscale;
      };
      # MagicDNS (*.ts.net) needs systemd-resolved so tailscaled can inject the
      # tailnet split-DNS route. Without it, lookups fall through to the microvm
      # dnsmasq (Cloudflare-only) and every ts.net name NXDOMAINs.
      services.resolved.enable = true;

      services.udev.packages = [
        # Litra hidraw rules ship with customPackages.litra; see ./litra.nix.
        streamcontroller-rules
        (import ../../system/_streamcontroller.nix { inherit pkgs; }).package
        vial-rules
        # 99-platformio-udev.rules: per-board device nodes + silences esptool's
        # udev warning. dialout membership (above) covers plain ttyACM/ttyUSB.
        pkgs.platformio-core.udev
      ];

      # Fix Gigabyte motherboard immediate wake from suspend
      # Disable wakeup on: PCIe ports, Intel I226-V NIC, ASMedia USB 3.1 controller
      services.udev.extraRules = ''
        ACTION=="add", SUBSYSTEM=="pci", DRIVER=="pcieport", ATTR{power/wakeup}="disabled"
        ACTION=="add", SUBSYSTEM=="pci", ATTR{vendor}=="0x8086", ATTR{device}=="0x125c", ATTR{power/wakeup}="disabled"
        ACTION=="add", SUBSYSTEM=="pci", ATTR{vendor}=="0x1b21", ATTR{device}=="0x2142", ATTR{power/wakeup}="disabled"
      '';
    };
}
