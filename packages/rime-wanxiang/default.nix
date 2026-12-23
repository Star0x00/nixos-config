# nixpkgs 的 rime-wanxiang 只打包了上游源码，没有把 OpenCC 的 .txt 词典编译成
# .ocd2（emoji、简繁转换等 simplifier 过滤器需要）。这里沿用 nixpkgs 的
# src/version，并按上游 release 脚本补上编译步骤。
{
  stdenvNoCC,
  opencc,
  rime-wanxiang,
}:

stdenvNoCC.mkDerivation {
  pname = "rime-wanxiang";
  inherit (rime-wanxiang) src version;

  nativeBuildInputs = [ opencc ];

  dontConfigure = true;

  buildPhase = ''
    runHook preBuild

    cd opencc/wanxiang
    for f in *.txt; do
      case "$f" in
        Custom_*) continue ;;
      esac
      opencc_dict -i "$f" -o "''${f%.txt}.ocd2" -f text -t ocd2
      rm -f "$f"
    done
    cd ../..

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    cp -r . "$out"
    runHook postInstall
  '';
}
