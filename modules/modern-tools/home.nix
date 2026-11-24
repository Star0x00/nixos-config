# Extra user-side tools + their configs. Attached by ./system.nix when
# `my.modern-tools.enable && my.modern-tools.extra.enable`.
{
  pkgs,
  link,
  ...
}:

{
  config = {
    packages = with pkgs; [
      # github:Mic92/direnv-instant, wired up by modules/overlays.nix; its bash
      # hook is sourced by files/bashrc.d/75-direnv.sh.
      direnv-instant

      yazi
      gh
      starship
      jujutsu
      flyline
      tealdeer
      delta
      bat
      btop
      microfetch
      just

      neovim
      tree-sitter
      direnv
      nix-direnv

      # build-output monitor for `nix` (nom replacement); see `just rebuild-rom`.
      rom
    ];

    file.xdg_config = {
      "bat" = link "bat";
      "starship.toml" = link "starship.toml";
      "jj/config.toml" = link "jj/config.toml";
      "nvim" = link "nvim";
    };

    # Shell snippets for the tools above; ~/.bashrc sources ~/.bashrc.d/*.sh.
    # direnv-instant must come after starship/zoxide (50-65): both rewrite
    # PROMPT_COMMAND and would drop the hook.
    file.home = {
      ".bashrc.d/50-starship.sh" = link "bashrc.d/50-starship.sh";
      ".bashrc.d/55-flyline.sh" = link "bashrc.d/55-flyline.sh";
      ".bashrc.d/60-eza.sh" = link "bashrc.d/60-eza.sh";
      ".bashrc.d/65-zoxide.sh" = link "bashrc.d/65-zoxide.sh";
      ".bashrc.d/70-bat.sh" = link "bashrc.d/70-bat.sh";
      ".bashrc.d/75-direnv.sh" = link "bashrc.d/75-direnv.sh";
      ".bashrc.d/80-microfetch.sh" = link "bashrc.d/80-microfetch.sh";
      ".gitconfig" = link "git/.gitconfig";
    };
  };
}
