{
  description = "qwerhyy's NixOS configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    treefmt-nix.url = "github:numtide/treefmt-nix";
    treefmt-nix.inputs.nixpkgs.follows = "nixpkgs";

    helium-flake.url = "github:oxcl/nix-flake-helium-browser";
    helium-flake.inputs.nixpkgs.follows = "nixpkgs";

    # These keep their own nixpkgs.
    umbriel.url = "github:noctalia-dev/umbriel/cachix";
    luciole.url = "github:noctalia-dev/luciole/cachix";
    noctalia.url = "github:noctalia-dev/noctalia/cachix";
  };

  outputs =
    inputs@{
      self,
      nixpkgs,
      treefmt-nix,
      ...
    }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs { inherit system; };

      treefmt = treefmt-nix.lib.mkWrapper pkgs {
        projectRootFile = "flake.nix";
        programs.nixfmt.enable = true;
        programs.jq.enable = true;

        programs.stylua = {
          enable = true;
          settings = {
            column_width = 160;
            line_endings = "Unix";
            indent_type = "Spaces";
            indent_width = 2;
            quote_style = "AutoPreferSingle";
            call_parentheses = "None";
          };
        };
      };
    in
    {
      nixosConfigurations.desktop = nixpkgs.lib.nixosSystem {
        inherit system;
        specialArgs = {
          inherit inputs;
          user = "qwerhyy";
        };
        modules = [ ./hosts/desktop ];
      };

      devShells.${system}.default = pkgs.mkShell {
        name = "nixos-config";

        packages = [
          treefmt
          pkgs.nh
          pkgs.nixd
          pkgs.statix
          pkgs.deadnix

          pkgs.just
          pkgs.stow
          pkgs.jq
          pkgs.stylua
          pkgs.nixfmt
          pkgs.jujutsu
          pkgs.git
        ];
      };

      formatter.${system} = treefmt;

      packages.${system}.rime-wanxiang = pkgs.callPackage ./packages/rime-wanxiang {
        rime-wanxiang = pkgs.rime-wanxiang;
      };
    };
}
