# Steam Deck with Jovian NixOS. Lean, gaming-focused home; picks features
# individually instead of home-baseline. Aspect content lives in the sibling
# files (system.nix, jovian.nix, home.nix).
{
  inputs,
  den,
  packageSets,
  ...
}:
let
  meta = import ../../_lib/meta.nix;
in
{
  den.hosts.x86_64-linux.malenia = {
    users.${meta.username} = { };
    instantiate = inputs.nixpkgs-unstable.lib.nixosSystem;
    home-manager.module = inputs.home-manager-unstable.nixosModules.home-manager;
  };

  den.aspects.malenia = {
    includes = [
      den.aspects.rex
      den.aspects.nix-settings
      den.aspects.binary-caches
      den.aspects.celler-watch-store
      den.aspects.numtide-cache
      den.aspects.filesystem-tools
      den.aspects.gaming
      # home features (projected onto users via the host-aspects battery)
      den.aspects.bin
      den.aspects.plasma
      den.aspects.default-apps
      den.aspects.gram
      den.aspects.zen
    ];

    nixos =
      { lib, ... }:
      {
        # Keep the package set and registry on the same nixpkgs as the OS modules.
        nixpkgs.pkgs = packageSets.x86_64-linux.unstableSystem;
        nix.registry.nixpkgs.flake = lib.mkForce inputs.nixpkgs-unstable;

        # Unstable's 5.8.1 build misses @types/babel__traverse in pnpm's offline store.
        nixpkgs.overlays = [
          (_: _: { inherit (packageSets.x86_64-linux.plain) bash-language-server; })
        ];

        imports = [
          inputs.jovian-nixos.nixosModules.default
          inputs.agenix.nixosModules.default
          ./_hardware-configuration.nix
        ];

        age.secrets.attic-netrc = {
          file = "${inputs.dotfiles-secrets}/attic-netrc.age";
          mode = "0400";
          owner = meta.username;
        };
        age.secrets.attic-token = {
          file = "${inputs.dotfiles-secrets}/attic.token.age";
          mode = "0400";
          owner = meta.username;
        };
      };
  };
}
