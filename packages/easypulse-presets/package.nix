{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
}:

stdenvNoCC.mkDerivation {
  pname = "easypulse-presets";
  version = "0-unstable-2026-12-25";

  src = fetchFromGitHub {
    owner = "p-chan5";
    repo = "EasyPulse";
    rev = "e1691f9bf24f20848900eefd174dd4dea76f2ef9";
    hash = "sha256-N+igXiMK5u3qGhj1qoRyDWnslN5qDdn4wMTLLF08kxk=";
  };

  installPhase = ''
    runHook preInstall

    install -d $out/share/easyeffects/output/EasyPulse
    install -Dm644 p-chan5/*.json -t $out/share/easyeffects/output/EasyPulse
    install -Dm644 LICENSE $out/share/licenses/easypulse-presets/LICENSE

    runHook postInstall
  '';

  meta = {
    description = "High quality Easy Effects presets for headphones and earbuds";
    homepage = "https://github.com/p-chan5/EasyPulse";
    license = lib.licenses.gpl3Only;
    platforms = lib.platforms.all;
  };
}
