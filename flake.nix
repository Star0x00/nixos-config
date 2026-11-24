{
  description = "qwerhyy's NixOS configuration";

  inputs = {
    # ---------------------------------------------------------------- flakes
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    nix-maid.url = "git+https://codeberg.org/viperML/nix-maid";

    flyline.url = "github:HalFrgrd/flyline/bc658cff3919d6917986253be02ba1588a6843a3";
    noctalia.url = "github:noctalia-dev/noctalia";
    noctalia.inputs.nixpkgs.follows = "nixpkgs";
    helium-flake.url = "github:oxcl/nix-flake-helium-browser";
    helium-flake.inputs.nixpkgs.follows = "nixpkgs";

    flake-parts.url = "github:hercules-ci/flake-parts";

    treefmt-nix.url = "github:numtide/treefmt-nix";
    treefmt-nix.inputs.nixpkgs.follows = "nixpkgs";

    # Non-blocking direnv (replaces direnv's own shell hook, see
    # files/bashrc.d/45-direnv.sh). Only the built package is used, so its
    # build-time inputs follow ours.
    direnv-instant.url = "github:Mic92/direnv-instant";
    direnv-instant.inputs.nixpkgs.follows = "nixpkgs";
    direnv-instant.inputs.flake-parts.follows = "flake-parts";
    direnv-instant.inputs.treefmt-nix.follows = "treefmt-nix";

    # ------------------------------------------------------------ non-flakes
    # Plain source trees (`flake = false`), imported through `inputs`.
    rime-wanxiang.url = "github:amzxyz/rime-wanxiang/v18.2.1";
    rime-wanxiang.flake = false;
  };

  outputs =
    inputs@{
      self,
      nixpkgs,
      flyline,
      flake-parts,
      treefmt-nix,
      ...
    }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [ "x86_64-linux" ];

      imports = [
        treefmt-nix.flakeModule
      ];

      perSystem = {
        # `nix fmt` (formatter.<system>) and `nix flake check` (checks.<system>.treefmt)
        imports = [
          ./treefmt.nix
          ./devshell.nix
        ];
      };

      flake.nixosConfigurations =
        let
          lib = nixpkgs.lib;
          mkHost = (import ./lib { inherit lib inputs; }).mkHost;
        in
        {
          nixos = mkHost { hostDir = ./hosts/nixos; };
        };

      # Dev-shell templates for other repos: `nix flake init -t .#devshell`
      # (the flake must be git/jj-tracked for this to work).
      flake.templates.devshell = {
        path = ./templates/devshell;
        description = "flake-parts devShell with treefmt, nixd and linters";
      };

      flake.templates.default = self.templates.devshell;

      # Options of the nix-maid user submodule (`file`, `packages`, `systemd`, ...
      # as written in ./modules/user/maid), as a standalone options tree.
      # Consumed by nixd for option completion; see files/helix/languages.toml.
      flake.maidOptions =
        let
          users = self.nixosConfigurations.nixos.options.users.users;
        in
        (users.type.nestedTypes.elemType.getSubOptions [ ]).maid.type.getSubOptions [ ];
    };
}
