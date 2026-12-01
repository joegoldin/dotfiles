{ inputs, ... }:
{
  perSystem =
    { pkgs, ... }:
    {
      checks.gram-config =
        pkgs.runCommand "gram-config-tests"
          {
            nativeBuildInputs = [
              pkgs.nodejs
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
            python3 ${../home/_gram/test_config.py} ${inputs.gram} ${../home/_gram/nix-injections.scm}
            python3 ${../home/_gram/test_sync.py} ${../home/_gram/sync-jsonc.cjs} ${
              pkgs.callPackage ../home/_gram/jsonc-parser.nix { }
            } ${../home/_gram/settings.nix}
            touch "$out"
          '';
    };
}
