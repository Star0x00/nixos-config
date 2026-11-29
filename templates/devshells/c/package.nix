# build straight from this directory, without entering the devshell:
#   nix-build package.nix && ./result/bin/hello
#
# zig's own build system compiles the C sources with zig cc, so no
# make/cmake/meson involved. pkgs.zig.hook installs the zig phases:
# configure, build, check (`zig build test`) and install (`zig build install
# --prefix $out`). build.zig has no `test` step yet, so doCheck stays off.
let
    pins = import ./.tack { };
    pkgs = import pins.nixpkgs { };
in
pkgs.stdenv.mkDerivation {
    pname = "hello";
    version = "0.1.0";

    src = pkgs.lib.cleanSource ./.;

    nativeBuildInputs = [ pkgs.zig.hook ];

    meta.mainProgram = "hello";
}
