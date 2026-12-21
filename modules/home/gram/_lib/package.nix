{
  pkgs,
  src,
  rustOverlay,
  cargoHash ? (builtins.fromJSON (builtins.readFile ./vendor-hash.json)).hash,
}:
let
  upstream = (builtins.fromTOML (builtins.readFile "${src}/rust-toolchain.toml")).toolchain;
  rustBin = rustOverlay.lib.mkRustBin { } pkgs;
  toolchain = rustBin.fromRustupToolchain {
    inherit (upstream) channel targets;
    profile = "minimal";
  };
  rustPlatform = pkgs.makeRustPlatform {
    cargo = toolchain;
    rustc = toolchain;
  };
in
(pkgs.gram.override { inherit rustPlatform; }).overrideAttrs (
  final: old: {
    inherit src;
    version = (builtins.fromTOML (builtins.readFile "${src}/Cargo.toml")).workspace.package.version;
    cargoDeps = pkgs.rustPlatform.fetchCargoVendor {
      inherit src;
      inherit (final) pname version;
      hash = cargoHash;
    };
    # rav1d assembles its x86 SIMD routines with NASM.
    nativeBuildInputs =
      old.nativeBuildInputs ++ pkgs.lib.optional pkgs.stdenv.hostPlatform.isx86 pkgs.nasm;
    patches = (old.patches or [ ]) ++ [ ./file-location.patch ];
    postPatch = (old.postPatch or "") + ''
      mkdir -p crates/gram/src/gram/open_listener
      cp ${./file_location.rs} crates/gram/src/gram/open_listener/file_location.rs

      # Advertise Markdown explicitly so desktop file pickers recognize Gram as a handler.
      substituteInPlace crates/gram/resources/gram.desktop.in \
        --replace-fail 'MimeType=text/plain;' 'MimeType=text/plain;text/markdown;'
      substituteInPlace crates/gram/resources/info/DocumentTypes.plist \
        --replace-fail '<string>md</string>' '<string>md</string><string>markdown</string>'

      # Gram embeds its Nix grammar; extend it rather than installing a second one.
      cat ${./nix-injections.scm} >> crates/languages/src/nix/injections.scm
    '';
  }
)
