# Custom packages, that can be defined similarly to ones from nixpkgs
# You can build them using 'nix build .#example'
pkgs: {
  calagopus-wings = pkgs.callPackage ./calagopus-wings.nix { };

  mac-app-util = pkgs.callPackage ./mac-app-util { };

  google-chrome-stable = pkgs.writeShellScriptBin "google-chrome" ''
    exec -a $0 ${pkgs.google-chrome}/bin/google-chrome-stable $@
  '';

  helm-with-plugins = pkgs.wrapHelm pkgs.kubernetes-helm {
    plugins = with pkgs.kubernetes-helmPlugins; [
      helm-secrets
      helm-diff
      helm-s3
      helm-git
      helm-unittest
    ];
  };

  helmfile-with-plugins = pkgs.helmfile-wrapped.override {
    inherit
      (pkgs.wrapHelm pkgs.kubernetes-helm {
        plugins = with pkgs.kubernetes-helmPlugins; [
          helm-secrets
          helm-diff
          helm-s3
          helm-git
          helm-unittest
        ];
      })
      pluginsDir
      ;
  };

  litra = pkgs.callPackage ./litra.nix { };

  mkWindowsApp = pkgs.callPackage ./mkwindowsapp { };

  monmux = pkgs.callPackage ./monmux.nix { };

  plasma-applet-netspeed = pkgs.callPackage ./plasma-applets/netspeed.nix { };
  plasma-applet-resources-monitor = pkgs.callPackage ./plasma-applets/resources-monitor.nix { };

  shopt-script = pkgs.writeShellScriptBin "shopt" ''
    args="";
    for item in "$@"; do
      args="$args $item";
    done
    shopt $args;
  '';
}
