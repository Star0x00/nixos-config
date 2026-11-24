{
  config,
  lib,
  attachHome,
  ...
}:

let
  cfg = config.my.desktop.plasma;
in
{
  options.my.desktop.plasma.enable = lib.mkEnableOption "KDE Plasma 6 (X11 + Wayland sessions)";

  config = lib.mkMerge [
    (lib.mkIf cfg.enable {
      services.desktopManager.plasma6.enable = true;
    })

    # ---- user side: KDE-only packages + plasma dotfiles (./home.nix) ----
    (attachHome {
      inherit config lib;
      inherit (cfg) enable;
      path = ./home.nix;
    })
  ];
}
