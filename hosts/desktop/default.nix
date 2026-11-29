{ pkgs, user, ... }:

let
  nixos = ../../modules/nixosModule;
  maid = ../../modules/maidModule;
in
{
  imports = [
    ./hardware-configuration.nix

    (nixos + "/nix.nix")
    (nixos + "/overlays.nix")
    (nixos + "/pki.nix")
    (nixos + "/boot.nix")
    (nixos + "/network.nix")
    (nixos + "/maid.nix")
    (nixos + "/audio.nix")
    (nixos + "/shell.nix")
    (nixos + "/secrets.nix")
    (nixos + "/modern-tools.nix")
    (nixos + "/input-method.nix")
    (nixos + "/desktop.nix")
    (nixos + "/desktop-niri.nix")
    (nixos + "/desktop-plasma.nix")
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
      discord
      obsidian
      piliplus
    ];

    maid.imports = [
      (maid + "/shell.nix")
      (maid + "/secrets.nix")
      (maid + "/modern-tools.nix")
      (maid + "/ai.nix")
      (maid + "/audio.nix")
      (maid + "/input-method.nix")
      (maid + "/desktop.nix")
      (maid + "/desktop-niri.nix")
      (maid + "/desktop-plasma.nix")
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
