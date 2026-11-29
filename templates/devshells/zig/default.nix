let
    pins = import ./.tack { };
    pkgs = import pins.nixpkgs { };
    treefmt-nix = import "${pins.treefmt-nix.outPath}";
    treefmt = treefmt-nix.mkWrapper pkgs {
        projectRootFile = "default.nix";
        programs.zig.enable = true;
    };
in
pkgs.mkShell {
    name = "zig devshell";
    packages = with pkgs; [
        treefmt
        zig
        zig-zlint
        zigscient
    ];
}
