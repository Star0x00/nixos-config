{ pkgs, user, ... }:

{
  imports = [
    ./hardware-configuration.nix

    ../../modules/system/base.nix
    ../../modules/system/substituters.nix
    ../../modules/system/overlays.nix
    ../../modules/system/boot.nix
    ../../modules/system/security.nix

    ../../modules/desktop/desktop.nix

    ../../modules/user/packages.nix
    ../../modules/user/systemd.nix
    ../../modules/user/tmpfiles.nix
  ];

  networking.hostName = "desktop";

  users.users.${user} = {
    isNormalUser = true;
    description = "qwerhyy";
    extraGroups = [
      "networkmanager"
      "wheel"
    ];
    packages = with pkgs; [
      piliplus
    ];
  };

  time.timeZone = "Asia/Shanghai";

  i18n.extraLocaleSettings = {
    LC_ADDRESS = "zh_CN.UTF-8";
    LC_IDENTIFICATION = "zh_CN.UTF-8";
    LC_MEASUREMENT = "zh_CN.UTF-8";
    LC_MONETARY = "zh_CN.UTF-8";
    LC_NAME = "zh_CN.UTF-8";
    LC_NUMERIC = "zh_CN.UTF-8";
    LC_PAPER = "zh_CN.UTF-8";
    LC_TELEPHONE = "zh_CN.UTF-8";
    LC_TIME = "zh_CN.UTF-8";
  };

  system.stateVersion = "26.05";
}
