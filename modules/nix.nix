{ ... }:

{
  # Infrastructure, always on: without this no other module can evaluate.
  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
      "pipe-operators"
    ];

    # given the users in this list the right to specify additional substituters via:
    #    1. `nixConfig.substituters` in `flake.nix`
    # `@wheel` = group syntax (nix.conf(5)); note this is effectively root access
    # to the store, so it tracks whoever is in the wheel group.
    trusted-users = [ "@wheel" ];

    # the system-level substituters & trusted-public-keys
    substituters = [
      # cache mirror located in China
      # status: https://mirror.sjtu.edu.cn/
      "https://mirror.sjtu.edu.cn/nix-channels/store?priority=20"
      # status: https://mirrors.ustc.edu.cn/status/
      "https://mirrors.ustc.edu.cn/nix-channels/store?priority=10"

      "https://cache.nixos.org"
    ];

    trusted-public-keys = [ ];
    extra-substituters = [ "https://noctalia.cachix.org" ];
    extra-trusted-public-keys = [
      "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4="
    ];
  };

  # Allow unfree packages
  nixpkgs.config.allowUnfree = true;
}
