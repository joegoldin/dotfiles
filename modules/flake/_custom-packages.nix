# Leaf packages are composed alongside nixpkgs, not inserted into its fixpoint.
{ inputs, pkgs }:
let
  inherit (pkgs) lib;
  inherit (pkgs.stdenv.hostPlatform) isDarwin system;
  inherit (inputs.audiomemo.packages.${system}) audiomemo;
  whisper = lib.getBin inputs.nixpkgs.legacyPackages.${system}.whisper-cpp;
  # AudioMemo embeds the same tool path in its CLI wrapper and macOS app.
  # Remove the store context as well as the text so Nix won't build Whisper.
  withoutWhisper =
    text:
    builtins.appendContext
      (lib.replaceStrings [ ":${builtins.unsafeDiscardStringContext "${whisper}/bin"}" ] [ "" ] (
        builtins.unsafeDiscardStringContext text
      ))
      (removeAttrs (builtins.getContext text) [ (builtins.unsafeDiscardStringContext whisper.drvPath) ]);
in
import ./_pkgs pkgs
// {
  audiomemo =
    if isDarwin then
      audiomemo.overrideAttrs (old: {
        ldflags = map withoutWhisper old.ldflags;
        postInstall = withoutWhisper old.postInstall;
      })
    else
      audiomemo;
  fusion360 = inputs.fusion-360-flake.packages.${system}.fusion360;
}
