{ inputs, ... }:
{
  perSystem =
    { pkgs, ... }:
    {
      checks.gram-config =
        pkgs.runCommand "gram-config-tests"
          {
            nativeBuildInputs = [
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
            touch "$out"
          '';
    };
}
