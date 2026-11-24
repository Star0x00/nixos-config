# Shared helpers used by ./flake.nix and ./modules/default.nix.
#
# NOTE: this file uses the `pipe-operators` experimental feature (`|>`), so it
# must be enabled before any evaluation that imports it:
#     nix.settings.experimental-features = [ "pipe-operators" ];   # modules/nix.nix
# and, for the very first rebuild on a host that does not have it yet:
#     NIX_CONFIG="extra-experimental-features = pipe-operators" nixos-rebuild switch ...
{ lib, inputs }:

let
  inherit (builtins)
    attrNames
    pathExists
    readDir
    ;

  # Regular `*.nix` files, plus feature directories: a directory carrying a
  # `system.nix` (its NixOS half) or a classic `default.nix` aggregator.
  # `default.nix` / `system.nix` / `home.nix` are skipped as regular entries: they
  # are either aggregators or feature halves reached through their directory.
  isModuleEntry =
    dir: name: type:
    !(lib.hasPrefix "_" name)
    && (
      (
        type == "regular"
        && lib.hasSuffix ".nix" name
        && !(builtins.elem name [
          "default.nix"
          "system.nix"
          "home.nix"
        ])
      )
      || (
        type == "directory"
        && (pathExists (dir + "/${name}/system.nix") || pathExists (dir + "/${name}/default.nix"))
      )
    );

  # A feature directory is imported through its `system.nix`; the sibling
  # `home.nix` (nix-maid half) is attached by that module itself via attachHome.
  modulePath =
    dir: name:
    if pathExists (dir + "/${name}/system.nix") then dir + "/${name}/system.nix" else dir + "/${name}";

  # Real working tree of this repo. `{{home}}` is nix-maid's template variable
  # (src/maid/modules/file.nix), so links point at the editable checkout rather
  # than the store.
  repo = "{{home}}/nixos-config";
in
rec {
  link = subpath: { source = "${repo}/files/${subpath}"; };
  importTree =
    dir:
    let
      isEntry = name: type: isModuleEntry dir name type;
      entryPath = name: modulePath dir name;
    in
    dir
    |> readDir
    |> lib.filterAttrs isEntry
    |> attrNames
    |> map entryPath;

  # Attach a feature's maid half (`<feature>/home.nix`) to the configured user.
  # Called from a feature's `system.nix`, so the raw
  # `users.users.<user>.maid` path and the `my.maid.enable` check stay in one
  # place instead of being repeated in every feature.
  attachHome =
    {
      config,
      lib,
      enable,
      path,
    }:
    lib.mkIf (enable && config.my.maid.enable) {
      users.users.${config.my.maid.user}.maid.imports = [ path ];
    };

  # Build a host: <hostDir>/{default.nix,hardware-configuration.nix}, plus every
  # shared module in ../modules (each gated by its own `my.<name>.enable`).
  mkHost =
    {
      hostDir,
      system ? "x86_64-linux",
      # Extra modules appended last, e.g. `{ my.boot.kernel = "lts"; }`.
      extraModules ? [ ],
    }:
    lib.nixosSystem {
      inherit system;
      specialArgs = {
        inherit
          inputs
          importTree
          link
          attachHome
          ;
      };
      modules = [
        (hostDir + "/default.nix")
        ../modules
        inputs.nix-maid.nixosModules.default
      ]
      ++ extraModules;
    };
}
