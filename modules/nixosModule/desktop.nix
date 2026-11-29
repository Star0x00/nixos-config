{
  # X11 for Xwayland / Qt apps, plus KDE's display manager.
  services.xserver.enable = true;
  services.xserver.xkb = {
    layout = "us";
    variant = "";
  };

  services.displayManager = {
    plasma-login-manager.enable = true;
    defaultSession = "niri";
  };
}
