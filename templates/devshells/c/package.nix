# build straight from this directory:
#   nix build .# && ./result/bin/hello
#
# zig's own build system compiles the C sources with zig cc, so no
# make/cmake/meson involved. zig.hook installs the zig phases:
# configure, build, check (`zig build test`) and install (`zig build install
# --prefix $out`). build.zig has no `test` step yet, so doCheck stays off.
{
  lib,
  stdenv,
  zig,
}:

stdenv.mkDerivation {
  pname = "hello";
  version = "0.1.0";

  src = lib.sources.cleanSource ./.;

  nativeBuildInputs = [ zig.hook ];

  meta.mainProgram = "hello";
}
