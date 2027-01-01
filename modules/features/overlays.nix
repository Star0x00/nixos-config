{ inputs, ... }:

{
  nixpkgs.config.allowUnfree = true;

  # Custom packages used by modules/users/qwerhyy/desktop.
  # Every entry only reads `prev`, so one attrset is equivalent to a chain.
  nixpkgs.overlays = [
    (_final: prev: {
      flyline = inputs.flyline.packages.${prev.stdenv.hostPlatform.system}.default;
      nib = inputs.nib.packages.${prev.stdenv.hostPlatform.system}.default;
      helium = inputs.helium-flake.packages.${prev.stdenv.hostPlatform.system}.default;
      noctalia = inputs.noctalia.packages.${prev.stdenv.hostPlatform.system}.default;
      iosevka-star = inputs.iosevka-star.packages.${prev.stdenv.hostPlatform.system}.iosevka-star-mono;
      vivo-sans = prev.callPackage ../../packages/vivo-sans/package.nix { };
      typora-beta = prev.callPackage ../../packages/typora-beta/package.nix { };
      easypulse = prev.callPackage ../../packages/easypulse-presets/package.nix { };
      rmx = prev.callPackage ../../packages/rmx/package.nix { };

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
