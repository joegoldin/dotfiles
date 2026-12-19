{ lib, packaged }:
let
  # These sources are pinned to the registry's commit, not an automatically
  # updated Zed binary. The manifest pins its own Tree-sitter grammars.
  fetch =
    repository: rev:
    let
      parts = lib.splitString "/" (
        lib.removeSuffix ".git" (lib.removePrefix "https://github.com/" repository)
      );
    in
    (builtins.fetchTree {
      type = "github";
      owner = builtins.elemAt parts 0;
      repo = builtins.elemAt parts 1;
      inherit rev;
    }).outPath;
  build =
    id: pin:
    let
      src = fetch pin.repository pin.rev;
      manifest = builtins.fromTOML (builtins.readFile "${src}/extension.toml");
      rust = builtins.pathExists "${src}/Cargo.toml";
      builder = if rust then packaged.buildGramRustExtension else packaged.buildGramExtension;
    in
    builder (
      {
        inherit id src;
        inherit (manifest) version;
        grammars = lib.mapAttrs (
          _: g: (fetch g.repository (g.commit or g.rev)) + lib.optionalString (g ? path) "/${g.path}"
        ) manifest.grammars;
      }
      // lib.optionalAttrs rust {
        cargoLock = {
          lockFile = if id == "neocmake" then ./neocmake.Cargo.lock else "${src}/Cargo.lock";
          allowBuiltinFetchGit = true;
        };
      }
      // lib.optionalAttrs (id == "neocmake") {
        postPatch = "cp ${./neocmake.Cargo.lock} Cargo.lock";
      }
    );
in
(lib.getAttrs [
  "catppuccin-icons"
  "csharp"
  "git-firefly"
  "helm"
  "make"
  "swift"
  "terraform"
] packaged)
// lib.mapAttrs build (lib.importJSON ./extensions.json)
