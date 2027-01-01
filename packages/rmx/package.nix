{
  lib,
  stdenvNoCC,
  fetchurl,
  makeWrapper,
  fzf,
  gawk,
  coreutils,
  gnugrep,
  nushell,
}:

let
  sources = {
    x86_64-linux = {
      asset = "rmx-x86_64-unknown-linux-musl.tar.gz";
      hash = "sha256-bVmoY6mXQYr1Uh41kdTHtsTHOI6obqBzlw0kdIv5uCk=";
    };
    aarch64-linux = {
      asset = "rmx-aarch64-unknown-linux-musl.tar.gz";
      hash = "sha256-W8WYAfFh3g/9yx6IT2g2+B2+UQjr1Z5WkoBsz4RkzwM=";
    };
  };

  source =
    sources.${stdenvNoCC.hostPlatform.system}
      or (throw "rmx: unsupported system ${stdenvNoCC.hostPlatform.system}");

  runtimePath = lib.makeBinPath [
    fzf
    gawk
    coreutils
    gnugrep
  ];
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "rmx";
  version = "0.2.0";

  src = fetchurl {
    url = "https://github.com/uchouT/rmx/releases/download/v${finalAttrs.version}/${source.asset}";
    hash = source.hash;
  };

  sourceRoot = ".";

  nativeBuildInputs = [ makeWrapper ];

  installPhase = ''
    runHook preInstall

    install -Dm755 rmx $out/bin/rmx
    install -Dm755 rmx-select $out/bin/rmx-select

    wrapProgram $out/bin/rmx \
      --set SHELL "${lib.getExe nushell}"

    wrapProgram $out/bin/rmx-select \
      --prefix PATH : "$out/bin" \
      --prefix PATH : "${runtimePath}"

    install -Dm644 LICENSE $out/share/licenses/rmx/LICENSE
    install -Dm644 README.md $out/share/doc/rmx/README.md
    install -Dm644 CHANGELOG.md $out/share/doc/rmx/CHANGELOG.md

    runHook postInstall
  '';

  meta = {
    description = "Lightweight terminal session manager with groups";
    homepage = "https://github.com/uchouT/rmx";
    license = lib.licenses.mit;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    platforms = builtins.attrNames sources;
    mainProgram = "rmx";
  };
})
