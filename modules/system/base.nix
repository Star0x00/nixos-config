{ pkgs, ... }:

{
  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
      "pipe-operators"
    ];

    # trusted-users can add substituters; wheel is effectively root on the store.
    trusted-users = [ "@wheel" ];
  };

  networking.networkmanager.enable = true;

  # The account's login shell is host-inherent; this only registers them.
  environment.shells = with pkgs; [
    bash
    bashInteractive
  ];
}
