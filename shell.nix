# Dev shell: `nix-shell`, or direnv via `.envrc` (`use nix`).
let
  pins = import ./.tack { };
  pkgs = import pins.nixpkgs { system = "x86_64-linux"; };

  treefmt-nix = import "${pins.treefmt-nix.outPath}";

  treefmt = treefmt-nix.mkWrapper pkgs {
    projectRootFile = "default.nix";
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
pkgs.mkShell {
  name = "nixos-config";

  packages = [
    treefmt
    pkgs.tack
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
}
