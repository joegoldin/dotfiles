# User aspect: everything "joe" carries to every den-managed host;
# the OS account (pushed to hosts via provides.to-hosts) and the universal
# home features. Per-host group additions live in each host's system file
# (list definitions merge); host-specific home features ride on the host
# aspect via the host-aspects battery.
{ inputs, den, ... }:
let
  meta = import ../_lib/meta.nix;
  keys = import "${inputs.dotfiles-secrets}/keys.nix";
  loginKeys = [
    keys.${meta.username}
    keys.elphael
    keys.torrent
    keys.iphone-duo
  ];
in
{
  den.aspects.${meta.username} = {
    includes = [
      den.aspects.git
      den.aspects.nix-tools
      den.aspects.fish
      den.aspects.atuin
      den.aspects.gh
      den.aspects.gpg
      den.aspects.starship
    ];

    provides.to-hosts.nixos =
      {
        config,
        lib,
        pkgs,
        ...
      }:
      {
        # Login and encrypted-root recovery must accept the same workstation
        # keys. Host-local lists used to leave root/initrd on the old 1Password key.
        users.users.root.openssh.authorizedKeys.keys = loginKeys;
        boot.initrd.network.ssh.authorizedKeys = lib.mkIf config.boot.initrd.network.ssh.enable loginKeys;

        users.users.${meta.username} = {
          uid = 1000;
          isNormalUser = true;
          shell = pkgs.fish;
          openssh.authorizedKeys.keys = loginKeys;
          extraGroups = [
            "wheel"
            "networkmanager"
          ];
        };
      };

    provides.to-hosts.darwin =
      { pkgs, ... }:
      {
        users.users.${meta.username} = {
          # home-manager's darwin module derives home.homeDirectory from this
          home = "/Users/${meta.username}";
          shell = pkgs.fish;
          openssh.authorizedKeys.keys = loginKeys;
          description = meta.username;
        };
      };

    homeManager =
      { lib, pkgs, ... }:
      {
        programs.home-manager.enable = true;
        systemd.user.startServices = lib.mkDefault "sd-switch";

        home.username = lib.mkDefault meta.username;
        home.homeDirectory = lib.mkDefault (
          (if pkgs.stdenv.hostPlatform.isDarwin then "/Users/" else "/home/") + meta.username
        );

        # For ad-hoc nix tooling that reads ~/.config/nixpkgs (the flake and
        # home-manager use their own nixpkgs config); was in the baseline
        # dotconfig grab-bag, but belongs everywhere joe's home goes.
        xdg.configFile."nixpkgs/config.nix".text = ''
          { allowUnfree = true; }
        '';
      };
  };
}
