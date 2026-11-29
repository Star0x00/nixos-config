{
  pkgs,
  inputs,
  link,
  ...
}:

let
  # 万象拼音: scheme + dicts + lua from the pinned source tree. Linking only its
  # own files keeps rime's writable state (build/, *.userdb) in the real dir.
  wanxiang = inputs.rime-wanxiang;
  entries = builtins.readDir wanxiang;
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

  links = builtins.listToAttrs (
    map (name: {
      name = "fcitx5/rime/${name}";
      value.source = "${wanxiang}/${name}";
    }) files
    # 语法模型 (390 MB), needed by `grammar:` in wanxiang.schema.yaml; not in
    # the repo nor in the release assets.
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
  file.xdg_data = links // {
    "fcitx5/rime/default.custom.yaml" = link "fcitx5/rime/default.custom.yaml";
  };
}
