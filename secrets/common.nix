{ inputs, ... }:

{
  imports = [ inputs.sops-nix.nixosModules.sops ];

  sops = {
    useSystemdActivation = true;
    age.keyFile = "/var/lib/sops-nix/key.txt";
  };
}
