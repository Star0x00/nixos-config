{ pkgs, user, ... }:

let
  # Tools used by the ssh-add-pass and github-token units.
  secretTools = with pkgs; [
    pass
    gnupg
    openssh
    systemd
    coreutils
    gnused
    git
    keepassxc
  ];
in
{
  # ---- desktop session units ----
  systemd.user.services = {

    niri = {
      overrideStrategy = "asDropin";
      environment = {
        SSH_AUTH_SOCK = "%t/ssh-agent";
        TERMINFO_DIRS = "/etc/terminfo:/usr/share/terminfo:/lib/terminfo";
        XCURSOR_THEME = "Bibata-Modern-Ice";
        XCURSOR_SIZE = "24";
        XCURSOR_PATH = "%h/.local/share/icons:%h/.icons:/etc/profiles/per-user/${user}/share/icons:/run/current-system/sw/share/icons:/usr/share/icons:/usr/share/pixmaps";
        EDITOR = "nvim";
      };
    };

    # ---- secrets units ----
    # SSH_AUTH_SOCK is exported by the base shell snippet (dots/home/bash).
    ssh-add-pass = {
      description = "Load SSH keys from pass into the ssh-agent";
      requires = [ "ssh-agent.service" ];
      after = [ "ssh-agent.service" ];
      wantedBy = [ "default.target" ];
      path = secretTools;
      environment.SSH_AUTH_SOCK = "%t/ssh-agent";
      serviceConfig.Type = "oneshot";
      script = ''
        if ! key=$(pass show ssh/id_ed25519 2>/dev/null); then
          echo "ssh-add-pass: cannot decrypt 'pass show ssh/id_ed25519' (gpg-agent locked?)" >&2
          exit 0
        fi
        [ -n "$key" ] || exit 0
        printf '%s\n' "$key" | ssh-add - || echo "ssh-add-pass: ssh-add failed" >&2
      '';
    };

    github-token = {
      description = "Export GITHUB_TOKEN from pass into the user manager environment";
      before = [ "graphical-session-pre.target" ];
      wantedBy = [ "graphical-session-pre.target" ];
      path = secretTools;
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
      };
      script = ''
        tok=$(pass show api/github 2>/dev/null | head -n1)
        [ -n "$tok" ] || exit 0
        systemctl --user set-environment GITHUB_TOKEN="$tok"
      '';
    };
  };
}
