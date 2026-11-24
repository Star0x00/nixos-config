# Dev shell for working on this repo: the same toolchain the modules install
# (nixd/nixfmt), the repo's own treefmt wrapper from ./treefmt.nix (so `nix fmt`
# inside the shell is byte-identical to `nix fmt` outside), plus the linters.
{ config, pkgs, ... }:

{
  devShells.default = pkgs.mkShellNoCC {
    name = "nixos-config";

    packages = [
      # formatting / linting
      config.treefmt.build.wrapper
      pkgs.nixd
      pkgs.nixfmt
      pkgs.statix
      pkgs.deadnix

      # repo tooling
      pkgs.just
      pkgs.jq
      pkgs.jujutsu
      pkgs.git
    ];

    shellHook = ''
      echo "nixos-config devshell"
      echo "  just rebuild   # nixos-rebuild switch"
      echo "  just build     # nix-maid dotfiles/profile"
      echo "  just fmt        # treefmt (same wrapper)"
    '';
  };
}
