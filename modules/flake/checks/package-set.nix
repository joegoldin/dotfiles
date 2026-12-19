# Evaluation-only invariants: requesting drvPath exercises these assertions
# without building the check or any application.
{ inputs, packageSets, ... }:
{
  perSystem =
    {
      pkgs,
      lib,
      customPackages,
      system,
      ...
    }:
    {
      checks.package-sets =
        assert !(pkgs ? llm-agents);
        assert !(pkgs ? audiomemo);
        assert pkgs.unstable.hello.drvPath == packageSets.${system}.unstable.hello.drvPath;
        assert
          if pkgs.stdenv.hostPlatform.isDarwin then
            let
              inherit (customPackages.audiomemo) ldflags postInstall;
              toolPaths = lib.concatStringsSep "\n" (ldflags ++ [ postInstall ]);
            in
            !(lib.hasInfix "-whisper-cpp-" toolPaths)
            && !(lib.any (lib.hasInfix "-whisper-cpp-") (builtins.attrNames (builtins.getContext toolPaths)))
          else
            customPackages.audiomemo.drvPath == inputs.audiomemo.packages.${system}.audiomemo.drvPath;
        assert !(customPackages ? tailcat || customPackages ? zmx || customPackages ? llm-agents);
        assert pkgs.config.allowUnfree && pkgs.config.allowUnsupportedSystem;
        pkgs.runCommand "package-set-tests" { } ''
          touch "$out"
        '';
    };
}
