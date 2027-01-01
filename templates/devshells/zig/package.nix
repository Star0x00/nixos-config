# build straight from this directory:
#   nix build .# && ./result/bin/hello
#
# zig.hook provides the zig build phases; doCheck = true runs
# `zig build test` (the `test` step in build.zig).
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

  doCheck = true;

  meta.mainProgram = "hello";
}
