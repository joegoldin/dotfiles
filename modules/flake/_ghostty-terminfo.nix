# Only install terminal descriptions on hosts without the GUI.
{ pkgs, ... }:
{
  environment.systemPackages = [
    (
      if pkgs.stdenv.hostPlatform.isDarwin then
        pkgs.unstable.ghostty-bin.terminfo
      else
        pkgs.unstable.ghostty.terminfo
    )
  ];
}
