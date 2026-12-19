{
  inputs,
  lib,
  packageSets,
  ...
}:
{
  perSystem =
    { pkgs, ... }:
    {
      checks.local-ssh = import ./_lib/checks.nix {
        inherit
          inputs
          pkgs
          lib
          packageSets
          ;
      };
    };
}
