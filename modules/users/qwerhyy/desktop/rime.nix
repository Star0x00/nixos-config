{ pkgs, ... }:

let
  # 万象拼音: scheme + dicts + lua from the pinned source tree, with OpenCC
  # dictionaries compiled to .ocd2. Linking only its own files keeps rime's
  # writable state (build/, *.userdb) in the real dir.
  wanxiang = pkgs.callPackage ../../../../packages/rime-wanxiang { inherit (pkgs) rime-wanxiang; };
  entries = builtins.readDir "${wanxiang}";
  files = builtins.filter (
    name:
    let
      type = entries.${name};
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
  ) (builtins.attrNames entries);

  rimeRules = map (name: "L+ %h/.local/share/fcitx5/rime/${name} - - - - ${wanxiang}/${name}") files;

  # 语法模型 (390 MB), needed by `grammar:` in wanxiang.schema.yaml; not in
  # the repo nor in the release assets.
  gramModel = pkgs.fetchurl {
    name = "wanxiang-lts-zh-hans.gram";
    url = "https://cnb.cool/amzxyz/rime-wanxiang/-/releases/download/model/wanxiang-lts-zh-hans.gram";
    hash = "sha256-ne6fkTXkbdlTz9TSM9Vm2DnyRHc4UD1gRyEbIxPvi/Y=";
  };
in
{
  systemd.user.tmpfiles.rules = [
    "d %h/.local/share/fcitx5 0755 - - -"
    "d %h/.local/share/fcitx5/rime 0755 - - -"
  ]
  ++ rimeRules
  ++ [
    "L+ %h/.local/share/fcitx5/rime/wanxiang-lts-zh-hans.gram - - - - ${gramModel}"
  ];
}
