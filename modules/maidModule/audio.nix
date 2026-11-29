{ pkgs, link, ... }:

{
  packages = with pkgs; [
    mpv
    yt-dlp
  ];

  file.xdg_config = {
    "mpv" = link "mpv";
    "yt-dlp" = link "yt-dlp";
  };
}
