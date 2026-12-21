# No flake: pins come from .tack (`tack update`), everything else is plain nix.
#   just rebuild [host]  ->  nh os switch -f default.nix hosts.<host>
#   just dots           ->  stow dots/ into $HOME (works on any distro)
{
  system ? "x86_64-linux",
}:

let
  pins = import ./.tack { };
  lib = pins.nixpkgs.lib;
  pkgs = import pins.nixpkgs { inherit system; };
  user = "qwerhyy";

  hosts = {
    desktop = lib.nixosSystem {
      inherit system;
      specialArgs = {
        inputs = pins;
        inherit user;
      };
      modules = [ ./hosts/desktop ];
    };
  };
in
{
  inherit hosts pkgs;

  # nix-build default.nix -A toplevel (fallback without nh)
  inherit (hosts.desktop.config.system.build) toplevel;
}
