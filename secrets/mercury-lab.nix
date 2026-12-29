{ config, ... }:

{
  imports = [ ./common.nix ];

  # 与 desktop 共用 /var/lib/sops-nix/key.txt 和 secrets/desktop.yaml，
  # 需要哪个 secret 就在这里列出。
  sops = {
    defaultSopsFile = ./desktop.yaml;
    secrets = {
      cloudflare_tunnel_credentials.mode = "0400";
      knot_master_key = { };
      spindle_key.mode = "0400";
    };
    templates."knot.env" = {
      mode = "0400";
      restartUnits = [ "knot-rs.service" ];
      content = "KNOT_MASTER_KEY=${config.sops.placeholder.knot_master_key}\n";
    };
  };
}
