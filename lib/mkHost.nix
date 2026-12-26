{
  inputs,
  nixpkgs,
}:
{ host, system }:
nixpkgs.lib.nixosSystem {
  inherit system;
  specialArgs = {
    inherit inputs;
    # 唯一用户名来源；改名只需改这里（以及 modules/users/<name> 的目录名，可选）。
    username = "qwerhyy";
  };
  modules = [ ../hosts/${host} ];
}
