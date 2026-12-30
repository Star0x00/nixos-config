{ inputs, pkgs, ... }: {
  imports = [ inputs.luciole.nixosModules.default ];

  # X11 for Xwayland / Qt apps.
  services = {
    xserver.enable = true;
    xserver.xkb = {
      layout = "us";
      variant = "";
    };
    displayManager.defaultSession = "niri";
    pulseaudio.enable = false;
    pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
    };
    gvfs.enable = true;
  };

  hardware.bluetooth.enable = true;
  environment.systemPackages = with pkgs; [
    nwg-look
    xwayland-satellite
    qt6Packages.qt6ct
    bibata-cursors
    colloid-icon-theme
    adw-gtk3
    kdePackages.breeze

    go-musicfox
  ];

  fonts.packages = with pkgs; [
    vivo-sans
    iosevka-star
    maple-mono.NF-CN
    lxgw-wenkai-screen
    lxgw-wenkai
    nerd-fonts.symbols-only
    noto-fonts-color-emoji
  ];

  programs.niri.enable = true;

  security.rtkit.enable = true;

  programs.luciole.enable = true;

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
}
