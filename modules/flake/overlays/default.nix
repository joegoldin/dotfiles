# Custom packages and modifications exported as overlays.
# Overlay definitions live in ./_lib (invisible to import-tree).
{ inputs, packageSets, ... }:
{
  flake.overlays = builtins.removeAttrs (import ./_lib {
    inherit inputs packageSets;
  }) [ "unstableOverlays" ];
}
