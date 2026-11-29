# Dev shell: `nix-shell`, or direnv via `.envrc` (`use nix`).
let
  pins = import ./.tack { };
  pkgs = import pins.nixpkgs { system = "x86_64-linux"; };
in
pkgs.mkShellNoCC {
  name = "nixos-config";

  packages = with pkgs; [
    tack
    nh
    treefmt
    stylua
    nixd
    nixfmt
    statix
    deadnix

    just
    jq
    jujutsu
    git
  ];
}
