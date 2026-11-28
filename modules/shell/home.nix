# Shell entry points and the always-on bash snippets.
# Attached by ./system.nix when `my.shell.enable` is on. Feature snippets are
# linked by the modules that provide them: 30-pass.sh by modules/secrets, the
# 5x/6x/7x/80 ones by modules/modern-tools.
{ link, ... }:

{
  config = {
    file.home = {
      ".bashrc" = link "bashrc";
      ".zshrc" = link "zshrc";
      ".bashrc.d/10-env.sh" = link "bashrc.d/10-env.sh";
      ".bashrc.d/20-ssh-agent.sh" = link "bashrc.d/20-ssh-agent.sh";
      ".bashrc.d/40-shell.sh" = link "bashrc.d/40-shell.sh";
      ".ssh/config" = link "ssh/config";
    };
  };
}
