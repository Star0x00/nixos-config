let
    pins = import ./.tack { };
    pkgs = import pins.nixpkgs { };
    treefmt-nix = import "${pins.treefmt-nix.outPath}";
    treefmt = treefmt-nix.mkWrapper pkgs {
        projectRootFile = "default.nix";
        programs.clang-format.enable = true;
        programs.zig.enable = true;
    };
in
pkgs.mkShell {
    name = "c devshell";
    packages = with pkgs; [
        treefmt
        clang-tools
        zig
    ];
}
