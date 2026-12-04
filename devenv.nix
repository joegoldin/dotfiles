{
  pkgs,
  lib,
  ...
}:
# Minimal devenv.nix
{
  # https://devenv.sh/reference/options/
  profiles = lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
    ml.module.packages = [ (import ./modules/ai/_ml-python.nix pkgs) ];
  };

  cachix.enable = false;
  dotenv.enable = true;

  packages =
    with pkgs;
    [
      hello
      fish
      # example packages
      # go
      # (writeShellScriptBin "google-chrome" ''
      #   exec -a $0 ${google-chrome}/bin/google-chrome-stable $@
      # '')
    ]
    ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [
      # Linux specific packages
    ]
    ++ lib.optionals pkgs.stdenv.hostPlatform.isDarwin [
      # macOS specific packages
    ];

  enterShell = ''
    # hello
  '';
}
