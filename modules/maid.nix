# Infrastructure: the nix-maid user environment wrapper. This module only sets up
# `users.users.<my.maid.user>.maid` (the `_module.args` the nix-maid submodules
# need); every feature attaches its own `home.nix` to it through
# `lib/default.nix:attachHome`.
#
# Single flat file on purpose: it has no home half of its own, unlike the
# feature directories.
{
  config,
  lib,
  inputs,
  link,
  ...
}:

let
  cfg = config.my.maid;
in
{
  options.my.maid = {
    enable = lib.mkEnableOption "the nix-maid user environment";

    user = lib.mkOption {
      type = lib.types.str;
      default = "qwerhyy";
      description = ''
        Account that owns the nix-maid environment. The account itself is
        declared by the host (`users.users.<name>`); other modules attach their
        dotfiles/packages to `users.users.<user>.maid`.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    users.users.${cfg.user}.maid = {
      # nix-maid submodules only get `pkgs` in _module.args (see
      # src/nixos/default.nix in nix-maid); pass the flake inputs and the `link`
      # helper through so the features' home.nix files can use them.
      _module.args = {
        inherit inputs link;
        user = cfg.user;
      };
    };
  };
}
