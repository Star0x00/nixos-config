{ ... }:

{
  imports = [
    ../common/nix.nix
    ../common/substituters.nix
    ../common/boot.nix

    ../../secrets/mercury-lab.nix
    ../users/qwerhyy/server.nix
  ];
}
