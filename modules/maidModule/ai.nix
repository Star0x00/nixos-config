{ pkgs, link, ... }:

{
  packages = with pkgs; [
    nodejs-slim.npm
    nodejs-slim
    bun

    pi-coding-agent
  ];

  # Symlinks on purpose: edits in ~/.pi write through to the repo.
  file.home = {
    ".pi/agent/AGENTS.md" = link "pi/agent/AGENTS.md";
    ".pi/agent/mcp.json" = link "pi/agent/mcp.json";
    ".pi/agent/settings.json" = link "pi/agent/settings.json";
    # only package.json: node_modules next to it stays mutable (npm install)
    ".pi/agent/npm/package.json" = link "pi/agent/npm/package.json";
    ".pi/agent/skills" = link "pi/agent/skills";
  };
}
