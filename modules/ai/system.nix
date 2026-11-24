{
  config,
  lib,
  pkgs,
  attachHome,
  ...
}:

let
  cfg = config.my.ai;
in
{
  options.my.ai.enable = lib.mkEnableOption "LLM tools";

  config = lib.mkMerge [
    # ---- user side: extra tools + their configs/shell snippets (./home.nix) ----
    (attachHome {
      inherit config lib;
      enable = cfg.enable;
      path = ./home.nix;
    })
  ];
}
