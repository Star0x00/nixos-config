{ pkgs, ... }:

{
  # ssh-agent user unit; keys are loaded by maidModule/secrets.nix.
  programs.ssh.startAgent = true;
  # gcr's agent would shadow the real ssh-agent.
  services.gnome.gcr-ssh-agent.enable = false;

  # pass needs gpg-agent; pinentry must be able to prompt from a user service.
  programs.gnupg.agent = {
    enable = true;
    pinentryPackage = pkgs.pinentry-gnome3;
  };
}
