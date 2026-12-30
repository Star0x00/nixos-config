{ pkgs, ... }:

let
  # EasyPulse presets for EasyEffects. Symlinking them as local presets keeps
  # them usable for per-device autoloading, which community presets don't support.
  easypulseDir = "${pkgs.easypulse}/share/easyeffects/output/EasyPulse";
  easypulseRules = map (
    name: "L+ %h/.local/share/easyeffects/output/${name} - - - - ${easypulseDir}/${name}"
  ) (builtins.attrNames (builtins.readDir easypulseDir));
in
{
  systemd.user.tmpfiles.rules = [
    "d %h/.local/share/easyeffects 0755 - - -"
    "d %h/.local/share/easyeffects/output 0755 - - -"
  ]
  ++ easypulseRules;
}
