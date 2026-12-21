{ inputs, ... }:

{
  nixpkgs.config.allowUnfree = true;

  # Custom packages used by modules/user/packages.nix.
  # Every entry only reads `prev`, so one attrset is equivalent to a chain.
  nixpkgs.overlays = [
    (_final: prev: {
      flyline = inputs.flyline.packages.${prev.stdenv.hostPlatform.system}.default;
      helium = inputs.helium-flake.packages.${prev.stdenv.hostPlatform.system}.default;
      noctalia = inputs.noctalia.packages.${prev.stdenv.hostPlatform.system}.default;
      vivo-sans = prev.callPackage ../../packages/vivo-sans/package.nix { };

      # qq with Wayland IME flags.
      qq = prev.qq.override {
        commandLineArgs = [
          "--enable-features=UseOzonePlatform"
          "--ozone-platform=wayland"
          "--ozone-platform-hint=auto"
          "--enable-wayland-ime"
          "--wayland-text-input-version=3"
        ];
      };
    })
  ];
}
