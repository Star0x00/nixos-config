# Packages + dotfiles shared by every graphical session, independent of the
# compositor. Attached by ./system.nix when `my.desktop.enable` is on.
{
  pkgs,
  config,
  lib,
  link,
  user,
  ...
}:

let
  # kitty wants its main entry to be named kitty.conf, not config; link the
  # files instead of the directory so runtime state in ~/.config/kitty survives.
  kittyThemes = builtins.listToAttrs (
    map
      (f: {
        name = "kitty/${f}";
        value = link "kitty/${f}";
      })
      [
        "catppuccin_mocha.conf"
        "gruvbox_material_dark.conf"
        "kanagawa_dragon.conf"
        "rose-pine-dawn.conf"
        "tokyonight_night.conf"
      ]
  );
in
{
  config = {
    packages = with pkgs; [
      ghostty
      wl-clipboard
      helium
      thunderbird
      qq
      obsidian
      vicinae
      qt6Packages.qt6ct
      catppuccin-cursors.mochaLavender
      papirus-icon-theme

      maple-mono.NF-CN
      sarasa-gothic
      nerd-fonts.symbols-only
      noto-fonts-color-emoji
    ];

    # ---- autostart: launcher + terminal daemon, shared by every desktop ----
    # Mirrors the units shipped by the packages (nix-maid's `systemd.packages`
    # option is declared but never consumed). Both lose the race against kwin's
    # wayland socket, hence the short RestartSec.
    systemd.services = {
      vicinae = {
        description = "Vicinae launcher daemon";
        after = [ "graphical-session.target" ];
        # vicinae execs .desktop `Exec=` lines verbatim and many are relative
        # (`qq.desktop` is `Exec=qq %U`, KDE's are `systemsettings …`), so the
        # unit needs what a session PATH has. `%u` is not expanded in
        # Environment=, hence the literal profile path.
        environment.PATH = "/run/current-system/sw/bin:/etc/profiles/per-user/${user}/bin:${
          lib.makeBinPath [ pkgs.pulseaudio ]
        }";
        script = "exec ${pkgs.vicinae}/bin/vicinae server --replace";
        wantedBy = [ config.maid.systemdGraphicalTarget ];
        serviceConfig = {
          Restart = "always";
          RestartSec = 2;
          KillMode = "process";
        };
      };

      ghostty = {
        description = "Ghostty";
        after = [
          "graphical-session.target"
          "dbus.socket"
        ];
        requires = [ "dbus.socket" ];
        script = "exec ${pkgs.ghostty}/bin/ghostty --gtk-single-instance=true --initial-window=false";
        wantedBy = [ config.maid.systemdGraphicalTarget ];
        serviceConfig = {
          Type = "notify-reload";
          ReloadSignal = "SIGUSR2";
          BusName = "com.mitchellh.ghostty";
          Restart = "on-failure";
          RestartSec = 2;
        };
      };

      # Unlocked from `pass show secrets/keepassxc` via `--pw-stdin` (one
      # gpg-agent prompt at login). KeePassXC quits on window close by default,
      # which would end the unit, so close-to-tray is patched into its own ini.
      keepassxc = {
        description = "KeePassXC (database unlocked from pass)";
        after = [
          "graphical-session.target"
          "dbus.socket"
        ];
        requires = [ "dbus.socket" ];
        wantedBy = [ config.maid.systemdGraphicalTarget ];
        path = with pkgs; [
          pass
          gnupg
          gnused
          coreutils
        ];
        preStart = ''
          ini="''${XDG_CONFIG_HOME:-$HOME/.config}/keepassxc/keepassxc.ini"
          [ -f "$ini" ] || exit 0
          setkey() {
            sed -i "/^$2=/d" "$ini"
            if [ -n "$(sed -n "/^\[$1\]$/p" "$ini")" ]; then
              sed -i "/^\[$1\]$/a $2=$3" "$ini"
            else
              printf '\n[%s]\n%s=%s\n' "$1" "$2" "$3" >>"$ini"
            fi
          }
          setkey GUI ShowTrayIcon true
          setkey GUI MinimizeToTray true
          setkey GUI MinimizeOnStartup true
          setkey GUI MinimizeOnClose true
          # default: lock after 900s of idle (Config.cpp Security/LockDatabaseIdle)
          setkey Security LockDatabaseIdle false
        '';
        script = ''
          if ! pw=$(pass show secrets/keepassxc 2>/dev/null | head -n1); then
            echo "keepassxc: cannot read 'pass show secrets/keepassxc' (gpg-agent locked?)" >&2
            exit 0
          fi
          [ -n "$pw" ] || exit 0
          printf '%s\n' "$pw" |
            ${pkgs.keepassxc}/bin/keepassxc --pw-stdin --minimized "$HOME/vault/Passwords.kdbx"
        '';
        serviceConfig = {
          Restart = "on-failure";
          RestartSec = 2;
        };
      };
    };

    file.xdg_config = {
      # vicinae's settings.json is written by its GUI, so nix only owns an
      # imported file (imports stay untouched by vicinae). Must stay valid
      # JSON: a parse error makes vicinae ignore the whole file silently.
      "vicinae/nix.json".text = ''
        {
          "font": {
            "normal": { "family": "Sarasa UI SC" }
          },
          "theme": {
            "light": { "name": "catppuccin-latte" },
            "dark": { "name": "catppuccin-mocha" }
          },
          "launcher_window": {
            "rounding": 5,
            "client_side_decorations": { "border_width": 0 },
            "compact_mode": { "enabled": true }
          }
        }
      '';
      "ghostty/config" = link "ghostty/config";
      "ghostty/gtk.css" = link "ghostty/gtk.css";
      "fontconfig/fonts.conf" = link "fontconfig/fonts.conf";
      "mimeapps.list" = link "mimeapps.list";
      "kitty/kitty.conf" = link "kitty/kitty.conf";
      "kitty/quick-access-terminal.conf" = link "kitty/quick-access-terminal.conf";
    }
    // kittyThemes;
  };
}
