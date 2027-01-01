{
  inputs,
  config,
  ...
}:

let
  inherit (inputs) tangled;
  domain = "qwerhyy.cyou";
  did = "did:plc:nmxet4tykpbnxgvkrblq6mdb";
  cloudflareTunnelId = "a10579c9-5f21-484a-97bf-921bf896e565";
in
{
  imports = [
    tangled.nixosModules.knot-rs
    tangled.nixosModules.spindle
  ];

  services = {
    tangled.knot-rs = {
      enable = true;
      stateDir = "/data/tangled/knot";
      environmentFile = config.sops.templates."knot.env".path;
      openFirewall = false;
      settings = {
        server = {
          hostname = "knot.${domain}";
          admins = [ did ];
          listen_addr = "127.0.0.1:5555";
          ssh_listen_addr = "10.10.10.2:2222";
        };
        acl.admission = "closed";
        repo.contribution_policy = "collaborators";
        atproto.plc_directory = "https://plc.directory";
        contact.email = "2015782096@qq.com";
        lfs.store_path = "/data/tangled/knot/lfs";
        xrpc = {
          trusted_proxy_header = "x-forwarded-for";
          trusted_proxies = [
            "127.0.0.1"
            "::1"
          ];
        };
      };
    };

    tangled.spindle = {
      enable = true;
      keyPath = config.sops.secrets.spindle_key.path;
      contact.email = "2015782096@qq.com";
      artifactStores = {
        disk.dir = "/data/tangled/spindle/logs";
        s3.bucket = "";
      };
      cache = {
        backend = "disk";
        diskDir = "/data/tangled/spindle/cache";
        maxBytes = 20 * 1024 * 1024 * 1024;
      };
      pipelines = {
        workflowTimeout = "15m";
        nixCache = {
          readUrls = [
            "https://mirror.sjtu.edu.cn/nix-channels/store"
            "https://mirrors.ustc.edu.cn/nix-channels/store"
            "https://cache.nixos.org"
          ];
          trustedPublicKeys = [
            "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
          ];
        };
        microvm = {
          imageDir = "/data/tangled/spindle/images";
          overlayDir = "/data/tangled/spindle/overlays";
          enableKVM = true;
          limits.total.memoryMiB = 20 * 1024;
        };
      };
      server = {
        hostname = "spindle.${domain}";
        owner = did;
        listenAddr = "127.0.0.1:6555";
        dbPath = "/data/tangled/spindle/spindle.db";
        repoDir = "/data/tangled/spindle/repos";
        hydrant.dir = "/data/tangled/spindle/hydrant";
        admission = "closed";
        corsOrigins = [ "https://tangled.org" ];
        priorityKnots = [ "knot.${domain}" ];
      };
    };

    cloudflared = {
      enable = true;
      tunnels.${cloudflareTunnelId} = {
        credentialsFile = config.sops.secrets.cloudflare_tunnel_credentials.path;
        ingress = {
          "knot.${domain}" = "http://127.0.0.1:5555";
          "spindle.${domain}" = "http://127.0.0.1:6555";
        };
        default = "http_status:404";
      };
    };
  };

  systemd.tmpfiles.rules = [
    "d /data/tangled 0755 root root -"
    "d /data/tangled/spindle 0750 root root -"
    "d /data/tangled/spindle/repos 0750 root root -"
    "d /data/tangled/spindle/hydrant 0750 root root -"
    "d /data/tangled/spindle/logs 0750 root root -"
    "d /data/tangled/spindle/cache 0750 root root -"
    "d /data/tangled/spindle/overlays 0750 root root -"
    "d /data/tangled/spindle/images 0750 root root -"
    "L+ /data/tangled/spindle/images/nixos - - - - ${tangled.packages.x86_64-linux.spindle-nixos-image}"
  ];

  # knot SSH stays on the LAN only; HTTP is reached through the tunnel.
  networking.firewall.interfaces.eno1.allowedTCPPorts = [ 2222 ];
}
