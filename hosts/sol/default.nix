{
  lib,
  ...
}:

let
  daeConfigDir = ./dae/config.d;
  daeFragments =
    builtins.readDir daeConfigDir
    |> builtins.attrNames
    |> builtins.filter (lib.strings.hasSuffix ".dae")
    |> lib.lists.sort builtins.lessThan;
in
{
  imports = [
    ./hardware-configuration.nix
    ../../modules/profiles/workstation.nix
  ];

  networking = {
    hostName = "sol";
    networkmanager.unmanaged = [ "enp16s0u1u1" ];
    nat = {
      enable = true;
      externalInterface = "enp10s0";
      internalInterfaces = [ "enp16s0u1u1" ];
    };
    nftables.enable = true;
    firewall.filterForward = true;
    firewall.interfaces."enp16s0u1u1".allowedUDPPorts = [ 67 ];
  };

  # NetworkManager keeps the upstream link; networkd owns the USB NIC and hands
  # addresses to the host behind it. NAT shares the upstream connection.
  systemd.network.enable = true;
  systemd.network.networks."20-lan" = {
    matchConfig.Name = "enp16s0u1u1";
    address = [ "10.10.10.1/24" ];
    networkConfig = {
      DHCPServer = true;
      IPv6AcceptRA = false;
    };
    dhcpServerConfig = {
      PoolOffset = 3;
      PoolSize = 99;
      PersistLeases = "runtime";
      EmitDNS = true;
      DNS = "223.5.5.5";
    };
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

  services.dae = {
    enable = true;
    config =
      daeFragments
      |> map (name: builtins.readFile (daeConfigDir + "/${name}") + "\n")
      |> lib.strings.concatStrings;
  };

  system.stateVersion = "26.05";
}
