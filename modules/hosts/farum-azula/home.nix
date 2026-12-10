# This is your home-manager configuration file
# Use this to configure your home environment (it replaces ~/.config/nixpkgs/home.nix)
_: {
  den.aspects.farum-azula.homeManager = _: {
    # The home baseline already imports the Antigravity module.
    programs.antigravity-cli-nix.enable = true;

    services = {
      # lorri for nix-shell
      lorri.enable = true;

      gnome-keyring.enable = true;
    };
  };
}
