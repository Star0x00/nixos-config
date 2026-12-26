{ ... }:

{
  imports = [ ./common.nix ];

  # 与 desktop 共用 /var/lib/sops-nix/key.txt 和 secrets/desktop.yaml，
  # 需要哪个 secret 就在这里列出。
  sops = {
    defaultSopsFile = ./desktop.yaml;
    secrets = { };
  };
}
