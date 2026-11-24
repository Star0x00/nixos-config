# Rime config; 万象拼音 (wanxiang) is the only schema.
# Attached by ./system.nix when `my.inputMethod.enable` is on.
{
  pkgs,
  inputs,
  link,
  ...
}:

let
  # 万象拼音 (github:amzxyz/rime-wanxiang): scheme + dicts + lua scripts, linked
  # read-only from the store. Only 万象's own files are linked, so rime's
  # writable state (build/, *.userdb, installation.yaml) still lands in the
  # real directory.
  wanxiang = inputs.rime-wanxiang;
  wanxiangEntries = builtins.readDir wanxiang;
  wanxiangFiles = builtins.filter (
    name:
    let
      type = wanxiangEntries.${name};
    in
    (
      type == "directory"
      && builtins.elem name [
        "dicts"
        "lua"
        "opencc"
      ]
    )
    || (
      type == "regular"
      && (
        builtins.match "wanxiang.*\\.yaml" name != null
        || builtins.elem name [
          "default.yaml"
          "custom_phrase.dict.yaml"
          "custom_phrase.txt"
        ]
      )
    )
  ) (builtins.attrNames wanxiangEntries);
  wanxiangLinks = builtins.listToAttrs (
    map (name: {
      name = "fcitx5/rime/${name}";
      value.source = "${wanxiang}/${name}";
    }) wanxiangFiles
    # 万象语法模型 (RIME-LMDG, 390 MB), required by `grammar:` in
    # wanxiang.schema.yaml. Not shipped in the repo nor in the release assets.
    ++ [
      {
        name = "fcitx5/rime/wanxiang-lts-zh-hans.gram";
        value.source = pkgs.fetchurl {
          name = "wanxiang-lts-zh-hans.gram";
          url = "https://cnb.cool/amzxyz/rime-wanxiang/-/releases/download/model/wanxiang-lts-zh-hans.gram";
          hash = "sha256-6d3VAbfVNrxeoTRvj5AK5JpxmgW+NJ4KF8sn5xcUPKU=";
        };
      }
    ]
  );
in
{
  config = {
    file.xdg_data = wanxiangLinks // {
      "fcitx5/rime/default.custom.yaml" = link "fcitx5/rime/default.custom.yaml";
    };
  };
}
