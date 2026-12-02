{ inputs, ... }:
{
  perSystem =
    { pkgs, lib, ... }:
    let
      linuxDefaults = import ../home/_gram/linux-defaults.nix { inherit pkgs lib; };
      markdown = "text/markdown";
    in
    assert linuxDefaults.mimeApps.defaultApplications.${markdown} == "app.liten.Gram.desktop";
    assert linuxDefaults.mimeApps.associations.added.${markdown} == "app.liten.Gram.desktop";
    {
      checks.gram-config =
        pkgs.runCommandCC "gram-config-tests"
          {
            nativeBuildInputs = [
              pkgs.nodejs
              pkgs.rustc
              (pkgs.python3.withPackages (p: [
                p.json5
                p.tree-sitter
                p.tree-sitter-grammars.tree-sitter-nix
              ]))
            ];
            settings = builtins.toJSON (import ../home/_gram/settings.nix);
            keymap = builtins.toJSON (import ../home/_gram/keymap.nix);
          }
          ''
            patch --dry-run --fuzz=0 -p1 -d ${inputs.gram} < ${../home/_gram/file-location.patch}
            rustc --edition=2024 --test ${../home/_gram/file_location.rs} -o file-location-tests
            ./file-location-tests
            node ${../home/_gram/test_default_editor.cjs} ${../home/_gram/default-editor.js}

            mkdir -p apps/{Gram,Other}.app
            ln -s apps linked-apps
            mac_app_util=${./_pkgs/mac-app-util/mac-app-util.py}
            DRY_RUN=1 python3 "$mac_app_util" sync-trampolines linked-apps trampolines > default-launchers
            DRY_RUN=1 python3 "$mac_app_util" sync-trampolines linked-apps trampolines Gram.app > gram-excluded
            grep -F 'trampolines/Gram.app' default-launchers
            grep -F 'trampolines/Other.app' gram-excluded
            if grep -F 'trampolines/Gram.app' gram-excluded; then exit 1; fi

            python3 ${../home/_gram/test_config.py} ${inputs.gram} ${../home/_gram/nix-injections.scm}
            python3 ${../home/_gram/test_sync.py} ${../home/_gram/sync-jsonc.cjs} ${
              pkgs.callPackage ../home/_gram/jsonc-parser.nix { }
            } ${../home/_gram/settings.nix}
            touch "$out"
          '';
    };
}
