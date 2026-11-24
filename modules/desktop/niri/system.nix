{
  config,
  lib,
  attachHome,
  ...
}:

let
  cfg = config.my.desktop.niri;
in
{
  options.my.desktop.niri.enable = lib.mkEnableOption "niri (Wayland compositor)";

  config = lib.mkMerge [
    (lib.mkIf cfg.enable {
      programs.niri.enable = true;
    })

    # ---- user side: dotfiles + session dropin (./home.nix) ----
    (attachHome {
      inherit config lib;
      inherit (cfg) enable;
      path = ./home.nix;
    })
  ];
}
