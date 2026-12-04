# Leaf packages are composed alongside nixpkgs, not inserted into its fixpoint.
{ inputs, pkgs }:
let
  system = pkgs.stdenv.hostPlatform.system;
in
import ./_pkgs pkgs
// {
  # Keep upstream-built artifacts (and their binary-cache identities).
  inherit (inputs.audiomemo.packages.${system}) audiomemo;
  fusion360 = inputs.fusion-360-flake.packages.${system}.fusion360;
}
