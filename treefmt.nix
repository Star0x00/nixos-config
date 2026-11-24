# treefmt-nix module imported into `perSystem` by ./flake.nix.
# Drives `nix fmt` (formatter.<system>) and `nix flake check` (checks.<system>.treefmt).
# Keep in sync with ./treefmt.toml, which is the config plain `treefmt` reads
# (editors: files/nvim/lua/plugins/format.lua runs `treefmt --stdin`).
{ ... }:
{
  treefmt = {
    programs.stylua.enable = true;
    programs.jq.enable = true;
    programs.nixfmt.enable = true;
  };
}
