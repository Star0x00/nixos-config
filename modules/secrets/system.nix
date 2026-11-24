{
  config,
  lib,
  pkgs,
  attachHome,
  ...
}:

let
  cfg = config.my.secrets;
in
{
  options.my.secrets.enable = lib.mkEnableOption "ssh-agent + gpg-agent for pass";

  config = lib.mkMerge [
    (lib.mkIf cfg.enable {
      # ssh-agent user unit + SSH_AUTH_SOCK=$XDG_RUNTIME_DIR/ssh-agent,
      # filled by maid/units.nix:ssh-add-pass.
      programs.ssh.startAgent = true;
      # Only one agent may be installed; gcr's would shadow the real ssh-agent.
      services.gnome.gcr-ssh-agent.enable = false;

      # pass needs a working gpg-agent; pinentry must be able to prompt
      # from a non-tty user service, hence the graphical flavour.
      programs.gnupg.agent = {
        enable = true;
        pinentryPackage = pkgs.pinentry-gnome3;
      };
    })

    # ---- user side: API keys from pass, loaded by ~/.bashrc (./home.nix) ----
    (attachHome {
      inherit config lib;
      inherit (cfg) enable;
      path = ./home.nix;
    })
  ];
}
