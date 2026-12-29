{ ... }:

{
  imports = [
    ../common/nix.nix
    ../common/substituters.nix
    ../features/overlays.nix
    ../common/boot.nix
    ../features/security.nix

    ../../secrets/desktop.nix
    # ../features/mihomo.nix
    ../features/desktop.nix
    ../users/qwerhyy/desktop.nix
  ];

  networking.networkmanager.enable = true;
}
