# nix-maid's submodules only get `pkgs` in _module.args; expose the pins and
# the `link` helper to the modules under modules/maidModule.
{
  user,
  inputs,
  link,
  ...
}:

{
  users.users.${user}.maid._module.args = {
    inherit inputs link user;
  };
}
