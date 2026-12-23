{ pkgs, user, ... }:

{
  users.users.${user}.packages = with pkgs; [
    # tools
    btop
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
