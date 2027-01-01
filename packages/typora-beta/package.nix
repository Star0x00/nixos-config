{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeShellWrapper,
  alsa-lib,
  nss,
  gtk3,
  libgbm,
  libGL,
  cups,
  dbus,
  pango,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "typora-beta";
  version = "2.0.0-beta5";

  src = fetchurl {
    url = "https://download.typora.io/v2/linux/typora-x64.tar.gz";
    hash = "sha256-PG9oupIYV7krhBxycjwtaSDs2TtBUmJJItTUA8P88Ws=";
  };

  sourceRoot = "Typora-${finalAttrs.version}-linux-x64";

  nativeBuildInputs = [
    autoPatchelfHook
    makeShellWrapper
  ];

  buildInputs = [
    alsa-lib
    nss
    gtk3
    libgbm
  ];

  runtimeDependencies = map lib.attrsets.getLib [
    cups
    dbus
    pango
  ];

  installPhase = ''
    runHook preInstall

    mkdir -p $out/{bin,share,opt}
    cp -r . $out/opt/typora-beta
    cp -r usr/share/otty $out/share/

    install -Dm644 ${./typora-beta.png} $out/share/icons/hicolor/512x512/apps/typora-beta.png
    install -Dm644 ${./typora-beta.desktop} $out/share/applications/typora-beta.desktop

    makeShellWrapper $out/opt/typora-beta/typora-beta $out/bin/typora-beta \
      --add-flags "--ozone-platform-hint=auto --enable-features=WaylandWindowDecorations --enable-wayland-ime=true --wayland-text-input-version=3" \
      --prefix LD_LIBRARY_PATH : "${lib.strings.makeLibraryPath [ libGL ]}"

    runHook postInstall
  '';

  meta = {
    description = "A minimal Markdown editor and reader";
    homepage = "https://v2.typora.io/";
    license = lib.licenses.unfree;
    platforms = [ "x86_64-linux" ];
    mainProgram = "typora-beta";
  };
})
