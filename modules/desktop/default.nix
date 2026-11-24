# Desktop group aggregator: `desktop` itself has no `system.nix` (it is not a
# feature), only feature subdirectories — `general` (X11 + display manager) and
# one directory per session. `importTree` takes each subdirectory's `system.nix`;
# their `home.nix` halves are attached by those modules via `attachHome`.
{ importTree, ... }:

{
  imports = importTree ./.;
}
