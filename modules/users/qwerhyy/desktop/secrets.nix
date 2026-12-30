{ pkgs, ... }:

let
  # Tools used by the ssh-add-keys and github-token units.
  secretTools = with pkgs; [
    pass
    gnupg
    openssh
    systemd
    coreutils
    gnused
    git
  ];
in
{
  systemd.user.services = {
    # SSH_AUTH_SOCK is exported by the base shell snippet (dots/home/bash).
    ssh-add-keys = {
      description = "Load SSH keys from sops secrets into the ssh-agent";
      requires = [ "ssh-agent.service" ];
      after = [ "ssh-agent.service" ];
      wantedBy = [ "default.target" ];
      path = secretTools;
      environment.SSH_AUTH_SOCK = "%t/ssh-agent";
      serviceConfig.Type = "oneshot";
      script = ''
        secrets="ssh_ed25519_key ssh_mldsa44_ed25519_key"
        # sops-install-secrets can still be swapping /run/secrets during a switch.
        for _ in $(seq 1 50); do
          ready=1
          for secret in $secrets; do
            [ -r "/run/secrets/$secret" ] || ready=0
          done
          [ "$ready" = 1 ] && break
          sleep 0.2
        done

        rc=0
        for secret in $secrets; do
          keyfile="/run/secrets/$secret"
          if [ -r "$keyfile" ]; then
            ssh-add "$keyfile" || { echo "ssh-add-keys: ssh-add $secret failed" >&2; rc=1; }
          else
            echo "ssh-add-keys: cannot read $keyfile" >&2
            rc=1
          fi
        done
        exit $rc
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
