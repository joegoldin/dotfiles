{ packageSets, ... }:
{
  perSystem =
    { system, lib, ... }:
    let
      pkgs = packageSets.${system}.unstable;
    in
    {
      devShells = lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
        ml = pkgs.mkShellNoCC { packages = [ (import ./_ml-python.nix pkgs) ]; };
      };
    };
}
