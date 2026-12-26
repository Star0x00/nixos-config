{ username, ... }:

{
  imports = [ ./base.nix ];

  users.users.${username} = {
    extraGroups = [ "wheel" ];
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINT+WzW9LGGDbBqxxJVAnJjIN5JYbLtLxtGY9PmrS0fU qwerhyy@desktop"
    ];
  };
}
