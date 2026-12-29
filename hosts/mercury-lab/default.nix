{
  inputs,
  ...
}:

let
  sshKeys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINT+WzW9LGGDbBqxxJVAnJjIN5JYbLtLxtGY9PmrS0fU qwerhyy@sol"
    "ssh-mldsa44-ed25519 AAAAE3NzaC1tbGRzYTQ0LWVkMjU1MTkAAAVA+O3DILLEgFhhtSdtcj6Az9TDiqEquaATUs0ieXGkojGUpIKSQf1goCe4JDiWto1WfKdf4K7S7Nxxt8yxAXTlbE9Nb7TZxBsO5trME2CTVhpoPFVQAL7v2XkFh2fHOsGEe5QbW1x8Whv0mKQSDbb+rf5lAB/NN8iR0lydXz358ExOn9tnP6BY2dUA7myF307rHlzfbGE16ga51k2Xyd8YURLhdVzDWpMj2uuc9UR9wpiNzIG7Ms2FURHc0Tmi2Kp+lO6LP1PtJag/w85pmHivLBT8BNJ7xY3icYFlGZYQeZAYYdbxmC08SL49pXkGNlIdjtccHTZvmxmiPxo9MX/CEHzOr4hVkh21mW/l9QaQLZ3rZz9ugU6q9E4JZT1rqD+aEq1lh3lSnNRKpcO2G42cmELKGGlBKe5+OZPFcEORSIUF7Zn9/Y6ermqEayDpow0xfKm1HosYsofBHwiskbGMLq1UflmcpUaZutS0/Jp+u+mf9+wgNpxHibYt2v4/dw4boJUnFb5MnsxbXGlKuIjFOR/F8ZONgmGQmB6rpxIc3HZUyiIorwXjlIxu5HQIqXfeA0NihSMLB1zOJR5sLwhLTHdBYqfgXyiXpqQdO4wNryNGlzGWKi8TPvlnv76amD4SSmUcWpFP5KJFgOWGqwzdsAPsq9GG71+6sn3jokaAkdxyd6gMlyHRhvl8Bxc8uif4u4eM1r3y7Y1euojYIpewJz0Rqxze5taEcwY+C7mvtusA/d0MVnSyI8f2cCJTXKrKumal1JL8Zal+x3RH8Ah/zz5XNbtcWFMRKkoX9yvRx3qXQQk/NsQEnRgNoEBx2vuqEwnuLgNTRX6eLgZWkBSYWCxPZ937QUg9WpPfGWwww9uN86+opkSw8LlZwakY8DvdlPqrkTcmfTs3sdsYIzrcDjjtJ9e8CfPcDtLhvauibuQn4DOwwSD7YE2atwOpVgb640kCK5pTsjdlUDiuidUhrxtJ6uIzRrX0phSH3F4hU2zgDwMyBOpM6+FBTiMo/x8Wpxs1fcQ1ro8sV2kNQnEOhRTJ7/B59oSi+hFF0CFQmNbLHphD5wRd9iH/b+Kc1Csmjqu5/J9nD9ZJu15RGAlcs+bjoXRyVZ4wSVW91GDwRppRtvWGwL3MZ+5oMSXpos+ufkXLsfQoUPfHEgyTrODSOrXH83HL6Mk9rwl2BzbnK06IjWrIQY9Z8hwwxbnqPvKUBFcdCmkDCHjbL3l/j+zfqsUE7pN9PkRgKWrwvojWTReJ+MIELWr486dPcHOMoQ3oVmBlGnZwLk16Pk3hMTOf0SD/JQSvWLR5gNCSpg0ToXfkSWV4j/LrkvaiSroiXP5WHvpm7JxuJZwp7b96QVPca9x74s0WYV5k0Ktu5PBTW0aRDuaHr5azbqOpXkNprxW+lKQK67Xw62/G3xwtfxvmwqAHWmuzmh/WIfP0YbhRCjGx65VM0dHbLIwcSSPQ7aSC9jWsbGuXMMZzKgrMlB+j/iSZeNbl4d5b0kgWeRBaXh4EQ0aXOBoaGMw3hIU23mNxf99P+KyIyYC6495xf+xkJJ1C/k0i5MVbgAMWi3Nj0DH9LyyF4hvzIKEER0/NLY2NizGM15Arf8Ud+8Uhya7IYp1ZAsFirTdDUA2SIQdqwU1yoYWB/o7lx8Rv/6ImgupSaDV9dHp8uaf492eI3BJItax3BNeHymZZHhYL1cv8j3f4OSYaZkcTmxMuYWZ5gJaPz3Ac8MwX2Nboqlvn3J0TqRDB5FYPR93vuVpb7b0U/g/2FxqwKwAcwLkfYdGQO+BD qwerhyy@sol"
  ];
in
{
  imports = [
    inputs.disko.nixosModules.disko
    ./hardware-configuration.nix
    ./disko.nix
    ./tangled.nix
    ../../modules/profiles/lab-server.nix
  ];

  networking.hostName = "mercury-lab";

  networking.useDHCP = false;
  networking.useNetworkd = true;
  systemd.network.enable = true;
  systemd.network.networks."10-eno1" = {
    matchConfig.Name = "eno1";
    address = [ "10.10.10.2/24" ];
    gateway = [ "10.10.10.1" ];
    dns = [ "223.5.5.5" ];
    networkConfig.IPv6AcceptRA = false;
  };
  networking.nameservers = [ "223.5.5.5" ];

  time.timeZone = "Asia/Shanghai";

  i18n.defaultLocale = "en_US.UTF-8";
  i18n.extraLocaleSettings = {
    LC_ADDRESS = "zh_CN.UTF-8";
    LC_IDENTIFICATION = "zh_CN.UTF-8";
    LC_MEASUREMENT = "zh_CN.UTF-8";
    LC_MONETARY = "zh_CN.UTF-8";
    LC_NAME = "zh_CN.UTF-8";
    LC_NUMERIC = "zh_CN.UTF-8";
    LC_PAPER = "zh_CN.UTF-8";
    LC_TELEPHONE = "zh_CN.UTF-8";
    LC_TIME = "zh_CN.UTF-8";
  };

  services.openssh = {
    enable = true;
    ports = [ 22 ];
    openFirewall = true;
    settings = {
      PasswordAuthentication = false;
      PermitRootLogin = "prohibit-password";
      KbdInteractiveAuthentication = false;
    };
  };

  users.users.root.openssh.authorizedKeys.keys = sshKeys;
  security.sudo.wheelNeedsPassword = true;

  system.stateVersion = "26.11";
}
