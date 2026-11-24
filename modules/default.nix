# Aggregator for the shared modules. Every `*.nix` file next to this one is
# imported automatically (`lib/default.nix:importTree`); hosts enable what they
# need through the `my.<name>.enable` options declared inside each module.
{ importTree, ... }:

{
  imports = importTree ./.;
}
