# den (github:denful/den): the aspect engine on top of the dendritic
# pattern. Every .nix file under modules/ is a flake-parts module imported
# automatically by import-tree (paths containing "/_" are skipped); this one
# wires den itself plus repo-wide entity defaults.
{
  config,
  inputs,
  lib,
  den,
  ...
}:
{
  imports = [
    inputs.den.flakeModule
    inputs.flake-parts.flakeModules.touchup
  ];

  # Den defines an empty namespace export even when no namespaces are published.
  touchup.attr.denful.enable = (config.flake.denful or { }) != { };

  # Only explicit host-side batteries deliver user content after Den's migration.
  den.migrations.user-host-content.acknowledged = true;

  # Every user entity gets a home-manager environment.
  den.schema.user.classes = lib.mkDefault [ "homeManager" ];

  # Every host entity gets:
  #  - networking.hostName from its hostName option (hostname battery)
  #  - the host aspect tree's homeManager blocks projected onto its users
  #    (host-aspects battery); this is how hosts select home features
  #  - user-provided OS accounts and SSH keys via provides.to-hosts
  #  - the shared home-manager plumbing (useGlobalPkgs/backupCommand)
  den.schema.host.includes = [
    den.batteries.hostname
    den.batteries.host-aspects
    den.batteries.mutual-provider
    den.aspects.hm-settings
    den.aspects.ssh-host-keys
  ];

  # Default stateVersions; hosts that diverge override in their own aspect
  # (dectus mkForces 25.11, darwin uses its own integer scheme).
  den.default = {
    nixos = {
      system.stateVersion = lib.mkDefault "24.11";
      imports = [
        ./_ghostty-terminfo.nix
        # `unlock` alias for the initrd LUKS-unlock command (no-op off the encrypted
        # initrd-SSH hosts — see the module for details).
        ./_initrd-unlock.nix
        # fail2ban ignorecommand: never ban an IP with a recent successful SSH
        # key login (no-op where fail2ban is off — see the module for details).
        ./_fail2ban-key-exempt.nix
        # btop + gping (+ iputils) on every box, system-wide (see the module).
        ./_core-packages.nix
        # Prebuilt nix-index database on every box: wrapped nix-locate backs the
        # command-not-found handler, and comma (`,`) below rides the same db —
        # nothing to generate in ~/.cache/nix-index. torrent wires the darwin
        # flavor of this module itself.
        inputs.nix-index-database.nixosModules.default
      ];
      programs.nix-index-database.comma.enable = true;
      # mosh client + mosh-server on every box; sessions bootstrap over the
      # existing key-only sshd, then switch to UDP 60000-61000, which
      # openFirewall (default true) opens.
      programs.mosh.enable = true;
    };
    darwin.imports = [ ./_ghostty-terminfo.nix ];
    homeManager.home.stateVersion = lib.mkDefault "24.11";
  };
}
