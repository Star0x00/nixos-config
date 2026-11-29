{ pkgs, ... }:

{
  # The account's login shell is host-inherent; this only registers them.
  environment.shells = with pkgs; [
    bash
    bashInteractive
  ];
}
