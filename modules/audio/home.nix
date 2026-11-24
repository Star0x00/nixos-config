# mpv config. Attached by ./system.nix when `my.audio.enable` is on.
{
  link,
  pkgs,
  ...
}:

{
  config = {
    packages = with pkgs; [
      mpv
      yt-dlp
    ];
    file.xdg_config = {
      "mpv" = link "mpv";
      "yt-dlp" = link "yt-dlp";
    };
  };
}
