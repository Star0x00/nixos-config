{
  description = "C devshell template";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    treefmt-nix.url = "github:numtide/treefmt-nix";
    treefmt-nix.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs =
    {
      self,
      nixpkgs,
      treefmt-nix,
    }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs { inherit system; };

      treefmt = treefmt-nix.lib.mkWrapper pkgs {
        projectRootFile = "flake.nix";
        programs.clang-format.enable = true;
        programs.zig.enable = true;
      };
    in
    {
      devShells.${system}.default = pkgs.mkShell {
        name = "c devshell";
        packages = with pkgs; [
          treefmt
          clang-tools
          zig
        ];
      };

      packages.${system}.default = pkgs.callPackage ./package.nix { };

      formatter.${system} = treefmt;
    };
}
