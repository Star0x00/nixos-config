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

# just new foo -> modules/nixosModule/foo.nix
new name:
  @sed 's/CHANGEME/{{name}}/g' templates/module-template.nix > modules/nixosModule/{{name}}.nix
  @jj st --no-pager >/dev/null
  @echo "created modules/nixosModule/{{name}}.nix: import it from hosts/<host>/default.nix"
