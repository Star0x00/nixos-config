{
  pkgs,
  username,
  ...
}:

let
  # Tools used by the ssh-add-keys and github-token units.
  secretTools = with pkgs; [
    pass
    gnupg
    openssh
    systemd
    coreutils
    gnused
    git
    keepassxc
  ];

  # 万象拼音: scheme + dicts + lua from the pinned source tree, with OpenCC
  # dictionaries compiled to .ocd2. Linking only its own files keeps rime's
  # writable state (build/, *.userdb) in the real dir.
  wanxiang = pkgs.callPackage ../../../packages/rime-wanxiang { inherit (pkgs) rime-wanxiang; };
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
  imports = [ ./base.nix ];

  users.users.${username} = {
    extraGroups = [
      "networkmanager"
      "wheel"
    ];

    packages = with pkgs; [
      piliplus

      # tools
      btop
      stow
      nushell
      carapace
      vim
      ripgrep
      fd
      eza
      jq
      zoxide
      fzf
      nmap

      # ai
      nodejs-slim.npm
      nodejs-slim
      pi-coding-agent

      # audio
      mpv
      yt-dlp

      # desktop / graphical session
      noctalia
      ghostty
      wl-clipboard
      helium
      thunderbird
      qq
      obsidian
      typora-beta
      vicinae
      gram

      yazi
      gh
      jujutsu
      tealdeer
      delta
      lsof
      microfetch
      just

      neovim
      tree-sitter
      direnv
      nix-direnv
      nixd

      nh

      # secrets
      age
      sops
      pass
      gnupg
      openssh
      systemd
      coreutils
      gnused
      git
    ];
  };

  systemd.user.services = {
    # ---- secrets units ----
    # SSH_AUTH_SOCK is exported by the base shell snippet (dots/home/bash).
    ssh-add-keys = {
      description = "Load SSH keys from sops secrets into the ssh-agent";
      requires = [ "ssh-agent.service" ];
      after = [ "ssh-agent.service" ];
      wantedBy = [ "default.target" ];
      path = secretTools;
      environment.SSH_AUTH_SOCK = "%t/ssh-agent";
      serviceConfig.Type = "oneshot";
      script = ''
        secrets="ssh_ed25519_key ssh_mldsa44_ed25519_key"
        # sops-install-secrets can still be swapping /run/secrets during a switch.
        for _ in $(seq 1 50); do
          ready=1
          for secret in $secrets; do
            [ -r "/run/secrets/$secret" ] || ready=0
          done
          [ "$ready" = 1 ] && break
          sleep 0.2
        done

        rc=0
        for secret in $secrets; do
          keyfile="/run/secrets/$secret"
          if [ -r "$keyfile" ]; then
            ssh-add "$keyfile" || { echo "ssh-add-keys: ssh-add $secret failed" >&2; rc=1; }
          else
            echo "ssh-add-keys: cannot read $keyfile" >&2
            rc=1
          fi
        done
        exit $rc
      '';
    };

    github-token = {
      description = "Export GITHUB_TOKEN from pass into the user manager environment";
      before = [ "graphical-session-pre.target" ];
      wantedBy = [ "graphical-session-pre.target" ];
      path = secretTools;
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
      };
      script = ''
        tok=$(pass show api/github 2>/dev/null | head -n1)
        [ -n "$tok" ] || exit 0
        systemctl --user set-environment GITHUB_TOKEN="$tok"
      '';
    };
  };

  systemd.user.tmpfiles.rules = [
    "d %h/.local/share/fcitx5 0755 - - -"
    "d %h/.local/share/fcitx5/rime 0755 - - -"
  ]
  ++ rimeRules
  ++ [
    "L+ %h/.local/share/fcitx5/rime/wanxiang-lts-zh-hans.gram - - - - ${gramModel}"
  ];
}
