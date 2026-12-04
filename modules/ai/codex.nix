{ inputs, ... }:
{
  den.aspects.codex.homeManager = { pkgs, ... }: {
    imports = with inputs.agent-skills.homeManagerModules; [
      agent-skills
      codex
    ];
    programs.codex-nix = {
      enable = true;
      package = pkgs.unstable.codex;
    };
  };
}
