{ pkgs, ... }:

{
  # Nix < 2.37 cannot open SHA-256 Git repositories (NixOS/nix#16997).
  nix.package = pkgs.nixVersions.git;

  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
      "pipe-operators"
    ];

    # trusted-users can add substituters; wheel is effectively root on the store.
    trusted-users = [ "@wheel" ];
  };

  # The account's login shell is host-inherent; this only registers them.
  environment.shells = with pkgs; [
    bash
    bashInteractive
  ];
}
