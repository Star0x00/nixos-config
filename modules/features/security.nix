{ pkgs, ... }:

{
  # certs/root.crt is Caddy's local CA (public key only). A rebuilt Caddy data
  # dir generates a new root, so re-copy the file after such a rebuild.
  # security.pki.certificateFiles = [ ../../certs/root.crt ];

  # ssh-agent user unit; keys are loaded by modules/users/qwerhyy/desktop/secrets.nix.
  programs.ssh.startAgent = true;
  # gcr's agent would shadow the real ssh-agent.
  services.gnome.gcr-ssh-agent.enable = false;

  # pass needs gpg-agent; pinentry must be able to prompt from a user service.
  programs.gnupg.agent = {
    enable = true;
    pinentryPackage = pkgs.pinentry-gnome3;
  };
}
