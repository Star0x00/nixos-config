{ pkgs, ... }:

{
  # UEFI systemd-boot on linuxPackages_latest; swap for grub/linuxPackages here.
  boot = {
    kernelPackages = pkgs.linuxPackages;
    loader = {
      efi.canTouchEfiVariables = true;
      systemd-boot.enable = true;
    };
  };
}
