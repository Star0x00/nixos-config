# Everything that pulls secrets out of pass, user side: the API-key env snippet
# sourced by ~/.bashrc, the SSH key loader and the GITHUB_TOKEN export.
# Attached by ./system.nix when `my.secrets.enable` is on.
{
  pkgs,
  link,
  ...
}:

let
  unitPath = with pkgs; [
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
  config = {
    packages = unitPath;
    file.home.".bashrc.d/30-pass.sh" = link "bashrc.d/30-pass.sh";

    # ---- SSH keys from pass -------------------------------------------------------
    # SSH_AUTH_SOCK itself is exported by the base shell snippet (modules/shell).
    systemd.services.ssh-add-pass = {
      description = "Load SSH keys from pass into the ssh-agent";
      documentation = [
        "man:pass(1)"
        "man:ssh-add(1)"
      ];
      requires = [ "ssh-agent.service" ];
      after = [ "ssh-agent.service" ];
      wantedBy = [ "default.target" ];
      path = unitPath;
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

    # ---- GITHUB_TOKEN into the user manager environment ---------------------------
    systemd.services.github-token = {
      description = "Export GITHUB_TOKEN from pass into the user manager environment";
      documentation = [ "man:pass(1)" ];
      before = [ "graphical-session-pre.target" ];
      wantedBy = [ "graphical-session-pre.target" ];
      path = unitPath;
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
