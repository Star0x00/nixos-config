# Shared helpers for ./default.nix and the hosts.
{ lib, inputs }:

let
  # Real working tree of this repo. `{{home}}` is nix-maid's template variable,
  # so links point at the editable checkout and not at the store.
  repo = "{{home}}/nixos-config";
in
rec {
  link = subpath: { source = "${repo}/files/${subpath}"; };

  mkHost =
    {
      hostDir,
      user,
      system ? "x86_64-linux",
      # Extra modules appended last.
      extraModules ? [ ],
    }:
    lib.nixosSystem {
      inherit system;
      specialArgs = {
        inherit
          inputs
          link
          user
          ;
      };
      modules = [
        (hostDir + "/default.nix")
        inputs.nix-maid.nixosModules.default
      ]
      ++ extraModules;
    };
}
