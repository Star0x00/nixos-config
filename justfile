[private]
snapshot:
  @jj st --no-pager >/dev/null

lock *input:
  @NIX_CONFIG="access-tokens = github.com=$(gh auth token)" nix flake {{ if input == "" { "lock" } else { "update " + input } }}

fmt: snapshot
  @NIX_CONFIG="access-tokens = github.com=$(gh auth token)" nix fmt

rebuild: snapshot
  @NIX_CONFIG="access-tokens = github.com=$(gh auth token)" sudo nixos-rebuild switch --flake .#nixos

# Same as `rebuild`, but the build log is rendered by rom (dependency tree,
# timers, remote builders). nixos-rebuild's `--log-format` is passed to nix, so
# rom reads the internal-json stream from the pipe; rom itself runs as the user.
# rom is installed by modules/modern-tools/home.nix, i.e. only after a rebuild —
# first time use: `nix shell nixpkgs#rom`.
rebuild-rom: snapshot
  @NIX_CONFIG="access-tokens = github.com=$(gh auth token)" sudo nixos-rebuild switch --flake .#nixos --log-format internal-json 2>&1 | rom

build: snapshot
  nix profile remove dotfiles && nix profile add . && activate

# just new desktop/foo  ->  modules/desktop/foo.nix, option path my.desktop.foo
new path:
  @mkdir -p modules/$(dirname {{path}})
  @sed 's/my\.CHANGEME/my.{{ replace(path, "/", ".") }}/g' templates/module-template.nix > modules/{{path}}.nix
  @jj st --no-pager >/dev/null
  @echo "created modules/{{path}}.nix: enable my.{{ replace(path, "/", ".") }} in the host"
