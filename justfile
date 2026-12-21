[private]
snapshot:
  @jj st --no-pager >/dev/null

lock *pin:
  @tack update {{pin}}

look:
  @tack look -v

fmt: snapshot
  @treefmt

# `just rebuild` -> hosts/desktop; `just rebuild laptop` -> hosts/laptop.
# nh picks up rom for the build log automatically when stdout is a tty.
rebuild host="desktop": snapshot
  @nh os switch -f default.nix hosts.{{host}}

# Build + make it the boot default, without activating now.
boot host="desktop": snapshot
  @nh os boot -f default.nix hosts.{{host}}

# ---- dotfiles (GNU stow) ----
# Home packages mirror $HOME directly, so one target covers them all.
dots_home_fold := "bash zsh git npm"
dots_home_nofold := "ssh pi"
# Config packages mirror $XDG_CONFIG_HOME/<package>; only standalone files
# (starship.toml, mimeapps.list) live directly under $XDG_CONFIG_HOME.
dots_config_fold := "bat flow fontconfig fx go-musicfox gram helix hypr jj mineral mpv nvim stylus umbriel yt-dlp nushell"
dots_config_top := "starship mimeapps"
# Mutable/generated runtime state: keep the directories real in $HOME and
# only symlink our own files.
dots_config_nofold := "niri kitty ghostty fcitx5"

dots: snapshot
  @stow --dir=dots/home --target="$HOME" {{dots_home_fold}}
  @stow --no-folding --dir=dots/home --target="$HOME" {{dots_home_nofold}}
  @set -e; for pkg in {{dots_config_fold}}; do mkdir -p "$HOME/.config/$pkg"; stow --dir=dots/config --target="$HOME/.config/$pkg" "$pkg"; done
  @stow --dir=dots/config --target="$HOME/.config" {{dots_config_top}}
  @set -e; for pkg in {{dots_config_nofold}}; do mkdir -p "$HOME/.config/$pkg"; stow --no-folding --dir=dots/config --target="$HOME/.config/$pkg" "$pkg"; done

dots-dry:
  @stow -n -v --dir=dots/home --target="$HOME" {{dots_home_fold}}
  @stow -n -v --no-folding --dir=dots/home --target="$HOME" {{dots_home_nofold}}
  @set -e; for pkg in {{dots_config_fold}}; do mkdir -p "$HOME/.config/$pkg"; stow -n -v --dir=dots/config --target="$HOME/.config/$pkg" "$pkg"; done
  @stow -n -v --dir=dots/config --target="$HOME/.config" {{dots_config_top}}
  @set -e; for pkg in {{dots_config_nofold}}; do mkdir -p "$HOME/.config/$pkg"; stow -n -v --no-folding --dir=dots/config --target="$HOME/.config/$pkg" "$pkg"; done

dots-remove: snapshot
  @stow -D --dir=dots/home --target="$HOME" {{dots_home_fold}}
  @stow -D --no-folding --dir=dots/home --target="$HOME" {{dots_home_nofold}}
  @set -e; for pkg in {{dots_config_fold}}; do [ -d "$HOME/.config/$pkg" ] && stow -D --dir=dots/config --target="$HOME/.config/$pkg" "$pkg"; done
  @stow -D --dir=dots/config --target="$HOME/.config" {{dots_config_top}}
  @set -e; for pkg in {{dots_config_nofold}}; do [ -d "$HOME/.config/$pkg" ] && stow -D --no-folding --dir=dots/config --target="$HOME/.config/$pkg" "$pkg"; done

# just new foo -> modules/system/foo.nix
new name:
  @sed 's/CHANGEME/{{name}}/g' templates/module-template.nix > modules/system/{{name}}.nix
  @jj st --no-pager >/dev/null
  @echo "created modules/system/{{name}}.nix: import it from hosts/<host>/default.nix"
