_: {
  perSystem = { pkgs, ... }: {
    checks.haddock =
      assert import ./_lib/haddock-tests.nix { inherit pkgs; };
      pkgs.runCommand "haddock-tests" { } ''
        touch "$out"
      '';
  };
}
