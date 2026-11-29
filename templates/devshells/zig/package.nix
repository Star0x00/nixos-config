# build straight from this directory, without entering the devshell:
#   nix-build package.nix && ./result/bin/hello
#
# pkgs.zig.hook provides the zig build phases; doCheck = true runs
# `zig build test` (the `test` step in build.zig).
let
    pins = import ./.tack { };
    pkgs = import pins.nixpkgs { };
in
pkgs.stdenv.mkDerivation {
    pname = "hello";
    version = "0.1.0";

    src = pkgs.lib.cleanSource ./.;

    nativeBuildInputs = [ pkgs.zig.hook ];

    doCheck = true;

    meta.mainProgram = "hello";
}
