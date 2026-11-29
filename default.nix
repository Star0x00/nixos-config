# No flake: pins come from .tack (`tack update`), everything else is plain nix.
#   just rebuild [host]  ->  nh os switch -f default.nix hosts.<host>
#   nix-shell            ->  shell.nix (devshell)
{
  system ? "x86_64-linux",
}:

let
  pins = import ./.tack { };
  lib = pins.nixpkgs.lib;
  pkgs = import pins.nixpkgs { inherit system; };
  mkHost =
    (import ./lib {
      inherit lib;
      inputs = pins;
    }).mkHost;
  hosts = {
    desktop = mkHost {
      hostDir = ./hosts/desktop;
      user = "qwerhyy";
      inherit system;
    };
  };
  users = hosts.desktop.options.users.users;
in
{
  inherit hosts pkgs;

  # nix-build default.nix -A toplevel (fallback without nh)
  inherit (hosts.desktop.config.system.build) toplevel;

  # for nixd (files/helix/languages.toml)
  maidOptions = (users.type.nestedTypes.elemType.getSubOptions [ ]).maid.type.getSubOptions [ ];
}
