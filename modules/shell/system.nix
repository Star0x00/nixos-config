{
  config,
  lib,
  pkgs,
  attachHome,
  ...
}:

let
  cfg = config.my.shell;
in
{
  options.my.shell.enable = lib.mkEnableOption "bash/zsh as registered shells + their configs";

  config = lib.mkMerge [
    (lib.mkIf cfg.enable {
      # Register the shells in /etc/shells so `chsh` and tools that validate a
      # login shell accept them. Which shell the account actually uses is
      # host-inherent: `users.users.<name>.shell` lives in hosts/<name>/.
      environment.shells = with pkgs; [
        bash
        bashInteractive
      ];
    })

    # ---- user side: entry points + base snippets (./home.nix) ----
    (attachHome {
      inherit config lib;
      inherit (cfg) enable;
      path = ./home.nix;
    })
  ];
}
