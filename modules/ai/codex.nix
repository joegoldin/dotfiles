{ inputs, ... }:
{
  den.aspects.codex.homeManager = _: {
    imports = with inputs.agent-skills.homeManagerModules; [
      agent-skills
      codex
    ];
    programs.codex-nix.enable = true;
  };
}
