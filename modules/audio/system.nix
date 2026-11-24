{
  config,
  lib,
  attachHome,
  ...
}:

let
  cfg = config.my.audio;
in
{
  options.my.audio.enable = lib.mkEnableOption "pipewire (sound)";

  config = lib.mkMerge [
    (lib.mkIf cfg.enable {
      # Enable sound with pipewire.
      services.pulseaudio.enable = false;
      security.rtkit.enable = true;
      services.pipewire = {
        enable = true;
        alsa.enable = true;
        alsa.support32Bit = true;
        pulse.enable = true;
        # If you want to use JACK applications, uncomment this
        # jack.enable = true;
      };

      # Enable touchpad support (enabled default in most desktopManager).
      # services.libinput.enable = true;
    })

    # ---- user side: mpv config (./home.nix) ----
    (attachHome {
      inherit config lib;
      inherit (cfg) enable;
      path = ./home.nix;
    })
  ];
}
