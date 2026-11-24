{ config, lib, ... }:

let
  cfg = config.my.network;
in
{
  options.my.network = {
    enable = lib.mkEnableOption "NetworkManager";

    # Per-host, so it is not hardcoded in the shared module.
    hostName = lib.mkOption {
      type = lib.types.str;
      description = "Value for networking.hostName";
    };
  };

  config = lib.mkIf cfg.enable {
    networking.hostName = cfg.hostName;
    networking.networkmanager.enable = true;
  };
}
