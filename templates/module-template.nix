# Skeleton for a shared module. `just new <path>` copies it to
# modules/<path>.nix and fills in the option path (`just new desktop/foo`
# -> `my.desktop.foo`), then enable it in the host (`my.<...>.enable = true;`).
#
# For a nix-maid (non-NixOS) module, use modules/user/maid/ instead: those are
# plain nix-maid submodules with `packages`/`file`/`systemd` at the top level.
#
# Lives outside modules/ on purpose: everything under modules/ is imported
# automatically by `lib/default.nix:importTree`.
{ config, lib, ... }:

let
  cfg = config.my.CHANGEME;
in
{
  options.my.CHANGEME.enable = lib.mkEnableOption "CHANGEME";

  config = lib.mkIf cfg.enable {
  };
}
