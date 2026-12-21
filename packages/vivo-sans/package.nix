{
  lib,
  stdenvNoCC,
  fetchurl,
  unzip,
}:

stdenvNoCC.mkDerivation {
  pname = "vivo-sans";
  version = "2024-10-22";

  src = fetchurl {
    url = "https://developersstatic.vivo.com/developers/1cdcaef3b39848f290bf90346642ed1d/20241022/vivo%20Sans.zip";
    hash = "sha256-q6UW3rH33E2kUeRD4oTN+Ii36k7mEVjpKKT/tsJOqhE=";
  };

  nativeBuildInputs = [ unzip ];

  unpackPhase = ''
    runHook preUnpack
    unzip -q "$src" -d source
    runHook postUnpack
  '';

  sourceRoot = "source";

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/share/fonts/truetype/vivo-sans"
    find . -type f \( -iname '*.ttf' -o -iname '*.otf' \) -exec cp {} "$out/share/fonts/truetype/vivo-sans/" \;
    runHook postInstall
  '';

  meta = {
    description = "vivo Sans font family";
    homepage = "https://developers.vivo.com/font";
    license = lib.licenses.unfree;
    platforms = lib.platforms.all;
  };
}
