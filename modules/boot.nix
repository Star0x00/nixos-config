{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.my.boot;

  kernelPackages = {
    latest = pkgs.linuxPackages_latest;
    lts = pkgs.linuxPackages;
  };
in
{
  options.my.boot = {
    enable = lib.mkEnableOption "boot loader + kernel";

    loader = lib.mkOption {
      type = lib.types.enum [
        "systemd-boot"
        "grub"
      ];
      default = "systemd-boot";
      description = ''
        Which boot loader to install. Both are configured for UEFI:
        `systemd-boot` installs to the ESP, `grub` uses `efiSupport` with
        `nodev` so nothing is written to a disk MBR.
      '';
    };

    kernel = lib.mkOption {
      type = lib.types.enum [
        "latest"
        "lts"
      ];
      default = "latest";
      description = ''
        Kernel branch: `latest` = `linuxPackages_latest`,
        `lts` = `linuxPackages` (the current LTS).
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    boot.kernelPackages = kernelPackages.${cfg.kernel};

    boot.loader.efi.canTouchEfiVariables = true;

    boot.loader.systemd-boot.enable = cfg.loader == "systemd-boot";

    boot.loader.grub = lib.mkIf (cfg.loader == "grub") {
      enable = true;
      efiSupport = true;
      devices = [ "nodev" ];
    };
  };
}
