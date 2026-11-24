# Desktop base layer: X11 (for Xwayland / Qt apps) and the display manager.
# The sessions live in sibling directories; ../default.nix aggregates them.
{
  config,
  lib,
  attachHome,
  ...
}:

let
  cfg = config.my.desktop;
in
{
  options.my.desktop = {
    enable = lib.mkEnableOption "X11 + a display manager";

    displayManager = lib.mkOption {
      type = lib.types.enum [
        "plasma-login-manager"
        "sddm"
      ];
      default = "plasma-login-manager";
      description = ''
        Which display manager to enable. `plasma-login-manager` is KDE's own
        (package `kdePackages.plasma-login-manager`, service `plasmalogin`),
        `sddm` is the classic fallback. Only one of them is enabled.
      '';
    };

    defaultSession = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = "niri";
      example = "plasma";
      description = ''
        Value for `services.displayManager.defaultSession`. `null` leaves the
        nixpkgs default untouched.
      '';
    };
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.enable {
      # Enable the X11 windowing system.
      # You can disable this if you're only using the Wayland session.
      services.xserver.enable = true;

      # Configure keymap in X11
      services.xserver.xkb = {
        layout = "us";
        variant = "";
      };

      services.displayManager.sddm.enable = cfg.displayManager == "sddm";
      services.displayManager.plasma-login-manager.enable = cfg.displayManager == "plasma-login-manager";
      services.displayManager.defaultSession = lib.mkIf (cfg.defaultSession != null) cfg.defaultSession;
    })

    # ---- user side: packages + dotfiles shared by every session (./home.nix) ----
    (attachHome {
      inherit config lib;
      inherit (cfg) enable;
      path = ./home.nix;
    })
  ];
}
