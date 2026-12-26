{ config, pkgs, ... }:

{
  services.mihomo = {
    enable = true;
    configFile = config.sops.templates."mihomo-config.yaml".path;
    webui = pkgs.metacubexd;
  };
}
