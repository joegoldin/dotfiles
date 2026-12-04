# System-wide MCP servers, declared once and fanned out by the
# agent-skills module to Claude, Antigravity, and Codex.
_: {
  den.aspects.mcp.homeManager = _: {
    programs.agent-skills.mcpServers = {
      # ── Examples (uncomment + configure) ─────────────────────────────
      #
      # Zero-config NixOS/nixpkgs knowledge server. Commented out because the
      # agent-skills nix-helper skill already ships it plugin-scoped for
      # claude/codex; enabling it here would run a duplicate for Claude.
      # nixos.command = lib.getExe' pkgs.mcp-nixos "mcp-nixos";
      #
      # stdio example via npx (no package needed):
      # context7 = { command = "npx"; args = [ "-y" "@upstash/context7-mcp" ]; };
      #
      # Remote (HTTP) example: claude/antigravity use headers, codex uses
      # bearerTokenEnvVar; set whichever your agents need:
      # figma = { url = "https://mcp.figma.com/mcp"; bearerTokenEnvVar = "FIGMA_OAUTH_TOKEN"; };
    };
  };
}
