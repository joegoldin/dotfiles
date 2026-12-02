{ inputs, ... }:
{
  den.aspects.antigravity.homeManager = _: {
    imports = with inputs.agent-skills.homeManagerModules; [
      agent-skills
      antigravity
    ];
    programs.antigravity-cli-nix.enable = true;
  };
}
