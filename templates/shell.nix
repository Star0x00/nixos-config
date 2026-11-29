# copy to <repo>/shell.nix; `nix-shell` or direnv (`use nix`)
let
  pins = import ./.tack { };
  pkgs = import pins.nixpkgs { system = "x86_64-linux"; };
in
pkgs.mkShellNoCC {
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
    git
  ];
}
