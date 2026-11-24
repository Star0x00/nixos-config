{
  config,
  lib,
  pkgs,
  attachHome,
  ...
}:

let
  cfg = config.my.modern-tools;
in
{
  options.my.modern-tools.enable = lib.mkEnableOption "Base modern tools";
  options.my.modern-tools.extra.enable = lib.mkEnableOption "Extra modern tools";

  config = lib.mkMerge [
    (lib.mkIf cfg.enable {
      environment.systemPackages = with pkgs; [
        git
        vim
        ripgrep
        fd
        eza
        jq
        zoxide
      ];
    })

    # ---- user side: extra tools + their configs/shell snippets (./home.nix) ----
    (attachHome {
      inherit config lib;
      enable = cfg.enable && cfg.extra.enable;
      path = ./home.nix;
    })
  ];
}
