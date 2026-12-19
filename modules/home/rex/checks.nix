{
  inputs,
  lib,
  packageSets,
  ...
}:
{
  perSystem =
    { pkgs, system, ... }:
    {
      checks =
        lib.optionalAttrs (builtins.hasAttr system inputs.rex.packages) {
          rex-config = pkgs.runCommand "rex-config-tests" { nativeBuildInputs = [ pkgs.python3 ]; } ''
            export PYTHONDONTWRITEBYTECODE=1
            python3 -m unittest discover -s ${./_lib} -p 'test_*.py'
            ${inputs.rex.packages.${system}.rex}/bin/rex config check ${./_lib/ghostty.lua}
            touch "$out"
          '';
        }
        // lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
          rex-linux =
            assert import ./_lib/linux-tests.nix { inherit lib; } == [ ];
            pkgs.runCommand "rex-linux-tests" { } ''
              touch "$out"
            '';
          rex-services = import ./_lib/service-checks.nix {
            inherit
              inputs
              pkgs
              lib
              packageSets
              ;
          };
        };
    };
}
