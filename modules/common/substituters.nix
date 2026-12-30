{ ... }:

{
  # Binary caches: the mirrors are only for speed, noctalia's avoids building it.
  nix.settings = {
    substituters = [
      "https://mirror.sjtu.edu.cn/nix-channels/store?priority=20"
      "https://mirrors.ustc.edu.cn/nix-channels/store?priority=10"
      "https://cache.nixos.org"
    ];

    trusted-public-keys = [ ];
    extra-substituters = [
      "https://noctalia.cachix.org"
      "https://star0x00.cachix.org"
    ];
    extra-trusted-public-keys = [
      "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4="
      "star0x00.cachix.org-1:DQYOR70Ic4Jr6IXu7Aiyqhy1WziqvwTMnq81/ltHZpg="
    ];
  };
}
