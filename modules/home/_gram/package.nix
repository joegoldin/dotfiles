{ pkgs, src }:
pkgs.gram.overrideAttrs (
  final: old: {
    inherit src;
    version = (builtins.fromTOML (builtins.readFile "${src}/Cargo.toml")).workspace.package.version;
    cargoDeps = pkgs.rustPlatform.fetchCargoVendor {
      inherit src;
      inherit (final) pname version;
      hash = "sha256-kdn9Oy/T9im4sWv2Wxzqp0/kQdsE8nDrtJl6a9BDVSw=";
    };
    # Gram embeds its Nix grammar. Add the dotfiles-specific attribute rules to
    # its upstream queries rather than installing a second Nix language.
    postPatch = (old.postPatch or "") + ''
      cat ${./nix-injections.scm} >> crates/languages/src/nix/injections.scm
    '';
  }
)
