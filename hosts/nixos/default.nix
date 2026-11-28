# Host: nixos.
{ pkgs, ... }:

{
  imports = [ ./hardware-configuration.nix ];

  my = {
    boot.enable = true;
    network = {
      enable = true;
      hostName = "nixos";
    };
    inputMethod.enable = true;
    desktop = {
      enable = true;
      niri.enable = true;
      plasma.enable = true;
    };
    audio.enable = true;
    maid.enable = true;
    shell.enable = true;
    secrets.enable = true;
    modern-tools = {
      enable = true;
      extra.enable = true;
    };
    ai.enable = true;
  };

  # The account is host-inherent (name, groups, password), so it lives here and
  # not in a shared module. `modules/maid` only attaches the nix-maid
  # environment to it, and other modules reference `my.maid.user`.
  users.users.qwerhyy = {
    isNormalUser = true;
    description = "qwerhyy";
    extraGroups = [
      "networkmanager"
      "wheel"
    ];
    packages = with pkgs; [
      discord
      obsidian
    ];
  };

  # Timezone + locale are host-inherent, so they live here instead of in a
  # shared module. `i18n.defaultLocale` is left at its nixpkgs default
  # (en_US.UTF-8); the LC_* overrides only change date/number formatting while
  # LC_MESSAGES stays C, i.e. program messages remain English.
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

  system.stateVersion = "26.05"; # Did you read the comment?
}
