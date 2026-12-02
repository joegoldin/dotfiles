{
  den.aspects.elphael.nixos = { config, ... }: {
    system.build.elphaelUnlockEnroll = config.system.build.tailnetUnlockEnroll;
    boot.initrd = {
      availableKernelModules = [ "igc" ];
      systemd.network.networks."10-unlock-wired" = {
        matchConfig.MACAddress = "04:7c:16:76:d0:3c";
        networkConfig.DHCP = "ipv4";
      };
    };
  };
}
