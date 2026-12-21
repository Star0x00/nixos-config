{ pkgs, user, ... }:

{
  users.users.${user}.packages = with pkgs; [
    # tools
    stow
    nushell
    carapace
    vim
    ripgrep
    fd
    eza
    jq
    zoxide
    fzf

    # ai
    nodejs-slim.npm
    nodejs-slim
    pi-coding-agent

    # audio
    mpv
    yt-dlp

    # desktop / graphical session
    noctalia
    ghostty
    wl-clipboard
    helium
    thunderbird
    qq
    obsidian
    vicinae
    qt6Packages.qt6ct
    papirus-icon-theme

    yazi
    gh
    jujutsu
    tealdeer
    delta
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

    # secrets
    pass
    gnupg
    openssh
    systemd
    coreutils
    gnused
    git
  ];
}
