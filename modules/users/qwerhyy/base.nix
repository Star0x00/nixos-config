{ username, ... }:

{
  users.users.${username} = {
    isNormalUser = true;
    description = username;
  };
}
