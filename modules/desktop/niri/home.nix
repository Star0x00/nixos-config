# niri user side: noctalia, ~/.config/niri linked read-only from the repo, and
# the session dropin that puts the per-user profile on PATH.
# Attached by ./system.nix when `my.desktop.niri.enable` is on.
{
  pkgs,
  link,
  ...
}:

{
  config = {
    packages = with pkgs; [
      noctalia
    ];

    # ~/.config/niri is linked read-only from the repo.
    file.xdg_config.niri = link "niri";

    systemd.services.niri = {
      overrideStrategy = "asDropin";
      environment = {
        PATH = "/etc/profiles/per-user/%u/bin:%h/.local/bin:%h/.local/share/npm/bin:%h/.bin:/usr/local/bin:/usr/bin:/usr/local/sbin";
        SSH_AUTH_SOCK = "%t/ssh-agent";
        TERMINFO_DIRS = "/etc/terminfo:/usr/share/terminfo:/lib/terminfo";
        XCURSOR_THEME = "Bibata-Modern-Ice";
        XCURSOR_SIZE = "24";
        XCURSOR_PATH = "%h/.local/share/icons:%h/.icons:/usr/share/icons";
        EDITOR = "nvim";
      };
    };
  };
}
