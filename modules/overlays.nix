{ inputs, ... }:

{
  # Single overlay. Every entry only reads `prev` (never `final`), so putting
  # them in one attrset is equivalent to chaining them and the order is
  # irrelevant.
  nixpkgs.overlays = [
    (_final: prev: {
      flyline = inputs.flyline.packages.${prev.stdenv.hostPlatform.system}.default;
      helium = inputs.helium-flake.packages.${prev.stdenv.hostPlatform.system}.default;
      noctalia = inputs.noctalia.packages.${prev.stdenv.hostPlatform.system}.default;
      direnv-instant = inputs.direnv-instant.packages.${prev.stdenv.hostPlatform.system}.default;

      # qq with Wayland IME flags, pinned to a specific beta build.
      qq = (
        prev.qq.override {
          commandLineArgs = [
            "--enable-features=UseOzonePlatform"
            "--ozone-platform=wayland"
            "--ozone-platform-hint=auto"
            "--enable-wayland-ime"
            "--wayland-text-input-version=3"
          ];
        }
      );
      # .overrideAttrs
      #   (old: {
      #     version = "3.2.35-54395";
      #     src = prev.fetchurl {
      #       url = "https://qqdl.gtimg.cn/qqfile/QQNT/9.9.37/beta/816b3c79/linuxqq_3.2.35-54395_amd64.deb";
      #       hash = "sha256-feA4YjJ6u9FtonEwQTaYyVF3grJxlK/Fk7w6v5tV+aw=";
      #     };
      #   });

      catppuccin-kde = prev.catppuccin-kde.override {
        flavour = [
          "mocha"
          "latte"
        ];
        accents = [
          "lavender"
        ];
        winDecStyles = [
          "modern"
          "classic"
        ];
      };
    })
  ];
}
