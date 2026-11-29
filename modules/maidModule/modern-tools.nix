{ pkgs, link, ... }:

{
  packages = with pkgs; [
    # see modules/nixosModule/overlays.nix
    direnv-instant

    yazi
    gh
    starship
    jujutsu
    flyline
    tealdeer
    delta
    bat
    btop
    lsof
    microfetch
    just

    neovim
    tree-sitter
    direnv
    nix-direnv
    nixd

    tack
    nh
  ];

  file.xdg_config = {
    "bat" = link "bat";
    "starship.toml" = link "starship.toml";
    "jj/config.toml" = link "jj/config.toml";
    "nvim" = link "nvim";
  };

  # ~/.bashrc sources ~/.bashrc.d/*.sh; direnv-instant comes after starship
  # and zoxide (50-65), both of which rewrite PROMPT_COMMAND.
  file.home = {
    ".bashrc.d/50-starship.sh" = link "bashrc.d/50-starship.sh";
    ".bashrc.d/55-flyline.sh" = link "bashrc.d/55-flyline.sh";
    ".bashrc.d/60-eza.sh" = link "bashrc.d/60-eza.sh";
    ".bashrc.d/65-zoxide.sh" = link "bashrc.d/65-zoxide.sh";
    ".bashrc.d/70-bat.sh" = link "bashrc.d/70-bat.sh";
    ".bashrc.d/75-direnv.sh" = link "bashrc.d/75-direnv.sh";
    ".bashrc.d/80-microfetch.sh" = link "bashrc.d/80-microfetch.sh";
    ".gitconfig" = link "git/.gitconfig";
  };
}
