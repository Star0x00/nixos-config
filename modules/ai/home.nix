# Extra user-side tools + their configs. Attached by ./system.nix when
# `my.modern-tools.enable && my.modern-tools.extra.enable`.
{
  pkgs,
  link,
  ...
}:

{
  config = {
    packages = with pkgs; [
      nodejs-slim.npm
      nodejs-slim
      bun

      pi-coding-agent
    ];

    file.home = {
      # ---- pi agent (symlinks on purpose: edits in ~/.pi write through) ----
      ".pi/agent/AGENTS.md" = link "pi/agent/AGENTS.md";
      ".pi/agent/mcp.json" = link "pi/agent/mcp.json";
      ".pi/agent/settings.json" = link "pi/agent/settings.json";
      # only package.json: node_modules next to it stays mutable (npm install)
      ".pi/agent/npm/package.json" = link "pi/agent/npm/package.json";
      ".pi/agent/skills" = link "pi/agent/skills";
    };
  };
}
