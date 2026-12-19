# Construct each common package policy once; aspects consume these values
# rather than importing nixpkgs again. Host-local overlays still extend stable.
{
  inputs,
  config,
  lib,
  ...
}:
let
  packageSets = lib.genAttrs config.systems (
    system:
    let
      mkSystemPackages =
        nixpkgs:
        import nixpkgs {
          inherit system;
          overlays = builtins.attrValues config.flake.overlays;
          config = {
            allowUnfree = true;
            allowUnsupportedSystem = true;
            experimental-features = "nix-command flakes";
          };
        };
      stable = mkSystemPackages inputs.nixpkgs;
      unstable = import inputs.nixpkgs-unstable {
        inherit system;
        overlays = (import ./overlays/_lib { inherit inputs packageSets; }).unstableOverlays;
        config = {
          allowUnfree = true;
          android_sdk.accept_license = true;
          # torch-bin incorrectly checks CUDA compatibility on Darwin too.
          problems.handlers.torch.unsupported-cuda-version = "warn";
        };
      };
      mkCustomPackages = pkgs: import ./_custom-packages.nix { inherit inputs pkgs; };
    in
    {
      inherit stable unstable mkCustomPackages;
      # Malenia needs unstable for the whole OS, not just for leaf packages.
      unstableSystem = mkSystemPackages inputs.nixpkgs-unstable;
      plain = inputs.nixpkgs.legacyPackages.${system};
      customPackages = mkCustomPackages stable;
    }
  );
in
{
  _module.args.packageSets = packageSets;
  flake.lib.packageSets = packageSets;

  perSystem = { system, ... }: {
    _module.args = {
      pkgs = packageSets.${system}.stable;
      inherit (packageSets.${system}) customPackages;
    };
  };
}
