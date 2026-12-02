# Auto-mode facts true only of these hosts. The shared rule lists live in
# agent-skills (modules/auto-mode-policy.nix) and reach every agent through
# its agent-skills Home Manager module; entries here concatenate onto them.
#
# `environment` holds facts the classifier should assume. Rules for what an
# agent may or may not do belong in agent-skills unless they name something
# that exists only on these machines.
{ ... }:
{
  den.aspects.auto-mode.homeManager =
    { ... }:
    {
      programs.agent-skills.autoMode.environment = [
        "The login shell is fish, not bash. Do not assume bash syntax works at an interactive prompt: `export VAR=value`, `VAR=value cmd`, `&>`, and process substitution are all bash-only. Scripts should declare their own interpreter rather than relying on the ambient shell."
        "Secrets managed by agenix or sops-nix decrypt at activation to /run/agenix or /run/secrets, readable by the user. Nix modules refer to those runtime paths as strings. The plaintext must never be copied elsewhere, echoed into the conversation, or committed."
      ];
    };
}
