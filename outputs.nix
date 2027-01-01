inputs:
let
  inherit (inputs) nixpkgs treefmt-nix;

  system = "x86_64-linux";
  pkgs = import nixpkgs {
    inherit system;
    config.allowUnfree = true;
  };

  mkHost = import ./lib/mkHost.nix {
    inherit inputs nixpkgs;
  };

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
  nixosConfigurations = {
    sol = mkHost {
      host = "sol";
      system = "x86_64-linux";
    };
    mercury-lab = mkHost {
      host = "mercury-lab";
      system = "x86_64-linux";
    };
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

  packages.${system} = {
    rime-wanxiang = pkgs.callPackage ./packages/rime-wanxiang {
      rime-wanxiang = pkgs.rime-wanxiang;
    };
    typora-beta = pkgs.callPackage ./packages/typora-beta/package.nix { };
    easypulse-presets = pkgs.callPackage ./packages/easypulse-presets/package.nix { };
    rmx = pkgs.callPackage ./packages/rmx/package.nix { };
  };

  templates = {
    devshell-c = {
      path = ./templates/devshells/c;
      description = "C devshell with zig toolchain";
    };
    devshell-zig = {
      path = ./templates/devshells/zig;
      description = "Zig devshell";
    };
  };
}
