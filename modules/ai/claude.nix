# Claude Code (claude-nix) + the agent-skills library.
{ inputs, ... }:
{
  den.aspects.claude.homeManager =
    { config, ... }:
    let
      homeDir = config.home.homeDirectory;
    in
    {
      imports = [
        inputs.agent-skills.homeManagerModules.claude
        inputs.agent-skills.homeManagerModules.agent-skills
      ];

      programs.claude-nix = {
        enable = true;

        # Punch host-side paths Claude needs to push/pull over SSH back
        # through the sandbox's read deny. 1Password's SSH agent socket
        # covers the agent-backed signing flow; known_hosts and ~/.ssh/config
        # cover host-key verification and per-host config. Private key files
        # (id_*) are deliberately omitted; using the 1Password agent is the
        # supported path here.
        extraSandbox.filesystem.allowRead = [
          "${homeDir}/.1password/agent.sock"
          "${homeDir}/.ssh/known_hosts"
          "${homeDir}/.ssh/known_hosts2"
          "${homeDir}/.ssh/config"
        ];
      };
    };
}
