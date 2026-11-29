{ inputs, ... }:

{
  # Every entry only reads `prev`, so one attrset is equivalent to a chain.
  nixpkgs.overlays = [
    (_final: prev: {
      flyline = inputs.flyline.packages.${prev.stdenv.hostPlatform.system}.default;
      helium = inputs.helium-flake.packages.${prev.stdenv.hostPlatform.system}.default;
      noctalia = inputs.noctalia.packages.${prev.stdenv.hostPlatform.system}.default;
      direnv-instant = inputs.direnv-instant.packages.${prev.stdenv.hostPlatform.system}.default;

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

      catppuccin-kde = prev.catppuccin-kde.override {
        flavour = [
          "mocha"
          "latte"
        ];
        accents = [ "lavender" ];
        winDecStyles = [
          "modern"
          "classic"
        ];
      };
    })
  ];
}
