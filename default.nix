# No flake: pins come from .tack (`tack update`), everything else is plain nix.
#   just rebuild  ->  nix-build default.nix -A toplevel + switch
#   nix-shell      ->  shell.nix (devshell)
{
  system ? "x86_64-linux",
}:

let
  pins = import ./.tack { };
  lib = pins.nixpkgs.lib;
  pkgs = import pins.nixpkgs { inherit system; };
  lib' = import ./lib {
    inherit lib;
    inputs = pins;
  };
  host = lib'.mkHost {
    hostDir = ./hosts/nixos;
    user = "qwerhyy";
    inherit system;
  };
  users = host.options.users.users;
in
{
  inherit (host.config.system.build) toplevel;

  inherit host pkgs;
  maidOptions = (users.type.nestedTypes.elemType.getSubOptions [ ]).maid.type.getSubOptions [ ];
}
