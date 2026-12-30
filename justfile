[private]
snapshot:
  @jj st --no-pager >/dev/null

# Nix reads GitHub credentials from `access-tokens` (not GITHUB_TOKEN), so pull
# the token from gh to avoid anonymous GitHub API rate limits on flake ops.
gh_token := `gh auth token 2>/dev/null || true`

lock *pin:
  @env NIX_CONFIG="access-tokens = github.com={{gh_token}}" nix flake update {{pin}}

look:
  @env NIX_CONFIG="access-tokens = github.com={{gh_token}}" nix flake metadata

fmt: snapshot
  @treefmt

# `just rebuild` -> hosts/sol; `just rebuild mercury-lab` -> that host.
# nh picks up rom for the build log automatically when stdout is a tty.
rebuild host="sol": snapshot
  @env NIX_CONFIG="access-tokens = github.com={{gh_token}}" nh os switch .#{{host}}

# Build + make it the boot default, without activating now.
boot host="sol": snapshot
  @env NIX_CONFIG="access-tokens = github.com={{gh_token}}" nh os boot .#{{host}}

# Deploy to a remote host that is already running NixOS.
rebuild-remote host="mercury-lab" target="root@10.10.10.2": snapshot
  @env NIX_CONFIG="access-tokens = github.com={{gh_token}}" nh os switch .#{{host}} --target-host {{target}}

# ---- dotfiles (GNU stow) ----
# Home packages mirror $HOME directly, so one target covers them all.
dots_home_fold := "bash zsh git npm"
dots_home_nofold := "ssh pi"
# Config packages mirror $XDG_CONFIG_HOME/<package>; only standalone files
# (starship.toml, mimeapps.list) live directly under $XDG_CONFIG_HOME.
dots_config_fold := "bat flow fontconfig helix hypr jj mpv nvim umbriel yt-dlp nushell"
dots_config_top := "starship mimeapps"
# Mutable/generated runtime state: keep the directories real in $HOME and
# only symlink our own files.
dots_config_nofold := "niri kitty ghostty"
# dots/local mirrors ~/.local directly (e.g. dots/local/share/... -> ~/.local/share/...).

dots: snapshot
  @stow --dir=dots/home --target="$HOME" {{dots_home_fold}}
  @stow --no-folding --dir=dots/home --target="$HOME" {{dots_home_nofold}}
  @set -e; for pkg in {{dots_config_fold}}; do mkdir -p "$HOME/.config/$pkg"; stow --dir=dots/config --target="$HOME/.config/$pkg" "$pkg"; done
  @stow --dir=dots/config --target="$HOME/.config" {{dots_config_top}}
  @set -e; for pkg in {{dots_config_nofold}}; do mkdir -p "$HOME/.config/$pkg"; stow --no-folding --dir=dots/config --target="$HOME/.config/$pkg" "$pkg"; done
  @mkdir -p "$HOME/.local"; stow --no-folding --dir=dots --target="$HOME/.local" local

dots-dry:
  @stow -n -v --dir=dots/home --target="$HOME" {{dots_home_fold}}
  @stow -n -v --no-folding --dir=dots/home --target="$HOME" {{dots_home_nofold}}
  @set -e; for pkg in {{dots_config_fold}}; do mkdir -p "$HOME/.config/$pkg"; stow -n -v --dir=dots/config --target="$HOME/.config/$pkg" "$pkg"; done
  @stow -n -v --dir=dots/config --target="$HOME/.config" {{dots_config_top}}
  @set -e; for pkg in {{dots_config_nofold}}; do mkdir -p "$HOME/.config/$pkg"; stow -n -v --no-folding --dir=dots/config --target="$HOME/.config/$pkg" "$pkg"; done
  @mkdir -p "$HOME/.local"; stow -n -v --no-folding --dir=dots --target="$HOME/.local" local

dots-remove: snapshot
  @stow -D --dir=dots/home --target="$HOME" {{dots_home_fold}}
  @stow -D --no-folding --dir=dots/home --target="$HOME" {{dots_home_nofold}}
  @set -e; for pkg in {{dots_config_fold}}; do [ -d "$HOME/.config/$pkg" ] && stow -D --dir=dots/config --target="$HOME/.config/$pkg" "$pkg"; done
  @stow -D --dir=dots/config --target="$HOME/.config" {{dots_config_top}}
  @set -e; for pkg in {{dots_config_nofold}}; do [ -d "$HOME/.config/$pkg" ] && stow -D --no-folding --dir=dots/config --target="$HOME/.config/$pkg" "$pkg"; done
  @[ -d "$HOME/.local" ] && stow -D --no-folding --dir=dots --target="$HOME/.local" local
