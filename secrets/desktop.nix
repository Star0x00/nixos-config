{
  config,
  pkgs,
  username,
  ...
}:

let
  renderTemplate =
    template: placeholders:
    pkgs.writeText template (
      builtins.replaceStrings (builtins.attrNames placeholders) (builtins.attrValues placeholders) (
        builtins.readFile ./templates/${template}
      )
    );
in
{
  imports = [ ./common.nix ];

  sops = {
    defaultSopsFile = ./desktop.yaml;

    secrets = {
      mihomo_sub_small = {
        owner = username;
        mode = "0400";
      };

      mihomo_sub_big = {
        owner = username;
        mode = "0400";
      };

      llm_deepseek_api_key = {
        owner = username;
        mode = "0400";
      };

      llm_minimax_cn_api_key = {
        owner = username;
        mode = "0400";
      };

      # SSH private keys; pass entries ssh/id_* are backups.
      ssh_ed25519_key = {
        owner = username;
        mode = "0400";
      };

      ssh_mldsa44_ed25519_key = {
        owner = username;
        mode = "0400";
      };
    };

    templates = {
      "mihomo-config.yaml" = {
        owner = username;
        mode = "0400";
        restartUnits = [ "mihomo.service" ];
        file = renderTemplate "mihomo-config.yaml" {
          "@MIHOMO_SUB_SMALL@" = config.sops.placeholder.mihomo_sub_small;
          "@MIHOMO_SUB_BIG@" = config.sops.placeholder.mihomo_sub_big;
        };
      };

      "llm.env" = {
        owner = username;
        mode = "0400";
        file = renderTemplate "llm.env" {
          "@LLM_DEEPSEEK_API_KEY@" = config.sops.placeholder.llm_deepseek_api_key;
          "@LLM_MINIMAX_CN_API_KEY@" = config.sops.placeholder.llm_minimax_cn_api_key;
        };
      };
    };
  };
}
