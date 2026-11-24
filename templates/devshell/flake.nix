{
  description = "devShell template: flake-parts + treefmt-nix";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    flake-parts.url = "github:hercules-ci/flake-parts";

    treefmt-nix.url = "github:numtide/treefmt-nix";
    treefmt-nix.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs =
    inputs@{ flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];

      imports = [
        inputs.treefmt-nix.flakeModule
      ];

      perSystem =
        { config, pkgs, ... }:
        {
          # `nix develop` — the treefmt wrapper is the same one `nix fmt` runs,
          # so formatting inside and outside the shell cannot drift.
          devShells.default = pkgs.mkShell {
            name = "devshell";

            packages = [
              config.treefmt.build.wrapper
              pkgs.nixd
              pkgs.nixfmt
              pkgs.statix
              pkgs.deadnix

              # project tooling: replace with what this repo needs.
              pkgs.just
              pkgs.jq
              pkgs.git
            ];
          };

          # `nix fmt` / `nix flake check`; add formatters as needed.
          treefmt = {
            projectRootFile = "flake.nix";
            programs.nixfmt.enable = true;
            programs.deadnix.enable = true;
            programs.statix.enable = true;
          };
        };
    };
}
