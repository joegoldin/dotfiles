{ inputs, ... }:
{
  perSystem =
    { pkgs, lib, ... }:
    let
      linuxDefaults = import ./_lib/linux-defaults.nix { inherit pkgs lib; };
      markdown = "text/markdown";
    in
    assert linuxDefaults.mimeApps.defaultApplications.${markdown} == "app.liten.Gram.desktop";
    assert linuxDefaults.mimeApps.associations.added.${markdown} == "app.liten.Gram.desktop";
    {
      checks.gram-language-servers =
        pkgs.runCommand "gram-language-server-tests"
          {
            servers = builtins.toJSON (import ./_lib/language-servers.nix { inherit pkgs; });
          }
          ''
            ${pkgs.python3}/bin/python3 ${./_lib/test_language_servers.py}
            touch "$out"
          '';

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
            settings = builtins.toJSON (
              import ./_lib/settings.nix { profileDirectory = "/etc/profiles/per-user/test"; }
            );
            keymap = builtins.toJSON (import ./_lib/keymap.nix);
          }
          ''
            patch --dry-run --fuzz=0 -p1 -d ${inputs.gram} < ${./_lib/file-location.patch}
            rustc --edition=2024 --test ${./_lib/file_location.rs} -o file-location-tests
            ./file-location-tests
            node ${./_lib/test_default_editor.cjs} ${./_lib/default-editor.js}

            mkdir -p apps/{Gram,Other}.app
            ln -s apps linked-apps
            mac_app_util=${../../flake/_pkgs/mac-app-util/mac-app-util.py}
            DRY_RUN=1 python3 "$mac_app_util" sync-trampolines linked-apps trampolines > default-launchers
            DRY_RUN=1 python3 "$mac_app_util" sync-trampolines linked-apps trampolines Gram.app > gram-excluded
            grep -F 'trampolines/Gram.app' default-launchers
            grep -F 'trampolines/Other.app' gram-excluded
            if grep -F 'trampolines/Gram.app' gram-excluded; then exit 1; fi

            python3 ${./_lib/test_config.py} ${inputs.gram} ${./_lib/nix-injections.scm}
            python3 ${./_lib/test_sync.py} ${./_lib/sync-jsonc.cjs} ${
              pkgs.callPackage ./_lib/jsonc-parser.nix { }
            } ${./_lib/settings.nix}
            touch "$out"
          '';
    };
}
