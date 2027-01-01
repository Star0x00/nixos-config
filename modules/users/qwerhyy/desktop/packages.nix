{ pkgs, username, ... }:

{
  users.users.${username}.packages = with pkgs; [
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
    nmap
    zmx
    rmx

    # ai
    nodejs-slim.npm
    nodejs-slim
    pi-coding-agent

    # audio
    mpv
    yt-dlp
    easypulse
    easyeffects

    # desktop / graphical session
    noctalia
    ghostty
    wl-clipboard
    helium
    thunderbird
    qq
    obsidian
    typora-beta
    vicinae
    gram
    throne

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
    nib
    statix
    deadnix

    nh

    # secrets
    age
    sops
    pass
    gnupg
    openssh
    systemd
    coreutils
    gnused
    git
  ];
}
