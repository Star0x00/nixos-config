{
  config,
  lib,
  pkgs,
  attachHome,
  ...
}:

let
  cfg = config.my.inputMethod;
in
{
  options.my.inputMethod.enable = lib.mkEnableOption "fcitx5 + rime";

  config = lib.mkMerge [
    (lib.mkIf cfg.enable {
      i18n.inputMethod = {
        enable = true;
        type = "fcitx5";
        fcitx5 = {
          waylandFrontend = true;
          addons = with pkgs; [
            fcitx5-rime
            catppuccin-fcitx5
          ];
        };
      };
    })

    # ---- user side: rime config + 万象拼音 (./home.nix) ----
    (attachHome {
      inherit config lib;
      inherit (cfg) enable;
      path = ./home.nix;
    })
  ];
}
