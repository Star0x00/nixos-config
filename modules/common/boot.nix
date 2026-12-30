{ pkgs, ... }:

{
  # UEFI systemd-boot on linuxPackages_latest; swap for grub/linuxPackages here.
  boot.kernelPackages = pkgs.linuxPackages;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.systemd-boot.enable = true;
}
