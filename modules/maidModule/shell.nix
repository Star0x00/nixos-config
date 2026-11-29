{ link, ... }:

{
  file.home = {
    ".bashrc" = link "bashrc";
    ".zshrc" = link "zshrc";
    ".bashrc.d/10-env.sh" = link "bashrc.d/10-env.sh";
    ".bashrc.d/20-ssh-agent.sh" = link "bashrc.d/20-ssh-agent.sh";
    ".bashrc.d/40-shell.sh" = link "bashrc.d/40-shell.sh";
    ".ssh/config" = link "ssh/config";
  };
}
