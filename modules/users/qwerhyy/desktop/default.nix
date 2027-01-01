{
  username,
  ...
}:

{
  imports = [
    ../base.nix
    ./packages.nix
    ./rime.nix
    ./easyeffects.nix
    ./secrets.nix
    ./study.nix
  ];

  users.users.${username} = {
    extraGroups = [
      "networkmanager"
      "wheel"
    ];
  };
}
