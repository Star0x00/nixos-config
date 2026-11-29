{ pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    git
    vim
    ripgrep
    fd
    eza
    jq
    zoxide
  ];
}
