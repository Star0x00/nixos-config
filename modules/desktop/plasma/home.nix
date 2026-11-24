# KDE-only user packages (+ plasma dotfiles, to be written).
# Attached by ./system.nix when `my.desktop.plasma.enable` is on.
{ pkgs, ... }:

let
  accel = name: exec: key: {
    name = "kglobalaccel/${name}.desktop";
    value.source = pkgs.writeTextFile {
      name = "${name}.desktop";
      text = ''
        [Desktop Entry]
        Type=Application
        Name=${name}
        Exec=${exec}
        NoDisplay=false
        X-KDE-GlobalShortcutType=Application
        X-KDE-Shortcuts=${key}
        Categories=Utility;
      '';
    };
  };
in
{
  config = {
    packages = with pkgs; [
      klassy
      kde-rounded-corners
      catppuccin-kde
      catppuccin-kvantum
    ];

    # ---- keybinds (Meta = Win; `Return` is QKeySequence PortableText) ----
    file.xdg_data = builtins.listToAttrs [
      (accel "vicinae-toggle" "${pkgs.vicinae}/bin/vicinae toggle" "Meta+Space")
      (accel "vicinae-toggle-clipboard" "${pkgs.vicinae}/bin/vicinae vicinae://launch/clipboard/history"
        "Meta+V"
      )
      (accel "ghostty-new-window" "${pkgs.ghostty}/bin/ghostty --gtk-single-instance=true" "Meta+Return")
      # ghostty has a CLI action for this: `ghostty +toggle-quick-terminal`
      # (its own `global:` keybind fails on xdg-desktop-portal-kde with
      # "An app id is required").
      (accel "ghostty-quick-terminal" "${pkgs.ghostty}/bin/ghostty +toggle-quick-terminal" "Meta+`")
    ];

    kconfig.settings = {
      # Four virtual desktops in a 2x2 grid. Id_1 is the one that already
      # existed (kept so the current desktop survives); the rest are new.
      kwinrc.Desktops = {
        Number = 4;
        Rows = 2;
        Id_1 = "8a2cb596-e42e-4b6c-8568-e2263368fbcf";
        Id_2 = "d49a6c27-1e83-4b56-9f02-58ad7c31e6b8";
        Id_3 = "2f5c1d34-9b7e-4c2a-8d61-3e04a7b95c12";
        Id_4 = "7b3e8a10-5c94-4f27-a1d8-62c9e0f4b735";
        Name_1 = "Code";
        Name_2 = "Note";
        Name_3 = "Fun";
        Name_4 = "Chat";
      };

      # Do not restore the previous session on login (no app re-launch).
      ksmserverrc.General.loginMode = "emptySession";

      kglobalshortcutsrc = {
        kwin = {
          # Win+Q closes the active window (default is Alt+F4).
          "Window Close" = "Meta+Q,Meta+Q,Close Window";

          # Keep only the Alt+Tab default (factory value: Alt+Tab\tMeta+Tab);
          # Meta+Tab is free but stays unbound.
          "Walk Through Windows" = "Alt+Tab,Alt+Tab,Walk Through Windows";

          # Win+` belongs to ghostty's global quick-terminal keybind.
          "Walk Through Windows of Current Application" =
            "Alt+`,Alt+`,Walk Through Windows of Current Application";
          "Walk Through Windows of Current Application (Reverse)" =
            "Alt+~,Alt+~,Walk Through Windows of Current Application (Reverse)";
          # Win+1..4 switch virtual desktop (desktop names are set in kwinrc
          # above; the shortcut entries are keyed by number, not by name).
          "Switch to Desktop 1" = "Meta+1,Meta+1,Switch to Desktop 1";
          "Switch to Desktop 2" = "Meta+2,Meta+2,Switch to Desktop 2";
          "Switch to Desktop 3" = "Meta+3,Meta+3,Switch to Desktop 3";
          "Switch to Desktop 4" = "Meta+4,Meta+4,Switch to Desktop 4";

          # Win+Shift+1..4 move the active window to that desktop.
          "Window to Desktop 1" = "Meta+Shift+1,Meta+Shift+1,Window to Desktop 1";
          "Window to Desktop 2" = "Meta+Shift+2,Meta+Shift+2,Window to Desktop 2";
          "Window to Desktop 3" = "Meta+Shift+3,Meta+Shift+3,Window to Desktop 3";
          "Window to Desktop 4" = "Meta+Shift+4,Meta+Shift+4,Window to Desktop 4";
        };

        plasmashell = {
          "activate task manager entry 1" = "none,none,Activate Task Manager Entry 1";
          "activate task manager entry 2" = "none,none,Activate Task Manager Entry 2";
          "activate task manager entry 3" = "none,none,Activate Task Manager Entry 3";
          "activate task manager entry 4" = "none,none,Activate Task Manager Entry 4";

          # Klipper's "Show Clipboard Items at Mouse Position" owns Meta+V by
          # default and wins over vicinae-toggle-clipboard; release it so
          # Win+V opens vicinae's clipboard history instead.
          "show-on-mouse-pos" = "none,none,Show Clipboard Items at Mouse Position";
        };
      };

      # Force windows onto a desktop: `desktops` is a desktop-id list (KDE
      # stores StringList values comma-separated, hence the plain uuid
      # string) and `desktopsrule = 2` is Rules::Force.
      kwinrulesrc = {
        ghostty = {
          Description = "ghostty -> desktop 1 (Code)";
          enabled = true;
          types = 1;
          wmclass = "com.mitchellh.ghostty";
          wmclassmatch = 1;
          desktops = "8a2cb596-e42e-4b6c-8568-e2263368fbcf";
          desktopsrule = 2;
        };

        steam = {
          Description = "steam -> desktop 3 (Fun, not installed yet)";
          enabled = true;
          types = 1;
          wmclass = "steam";
          wmclassmatch = 1;
          desktops = "2f5c1d34-9b7e-4c2a-8d61-3e04a7b95c12";
          desktopsrule = 2;
        };

        qq = {
          Description = "QQ -> desktop 4 (Chat)";
          enabled = true;
          types = 1;
          wmclass = "QQ";
          wmclassmatch = 1;
          desktops = "7b3e8a10-5c94-4f27-a1d8-62c9e0f4b735";
          desktopsrule = 2;
        };

        obsidian = {
          Description = "obsidian -> desktop 2 (Note)";
          enabled = true;
          types = 1;
          wmclass = "md.obsidian.Obsidian";
          wmclassmatch = 1;
          desktops = "d49a6c27-1e83-4b56-9f02-58ad7c31e6b8";
          desktopsrule = 2;
        };
      };
    };
  };
}
