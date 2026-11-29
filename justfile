[private]
snapshot:
  @jj st --no-pager >/dev/null

lock *pin:
  @tack update {{pin}}

look:
  @tack look -v

fmt: snapshot
  @treefmt

rebuild: snapshot
  #!/usr/bin/env bash
  set -euo pipefail
  system="$(nix-build default.nix -A toplevel --no-out-link)"
  sudo nix-env -p /nix/var/nix/profiles/system --set "$system"
  sudo "$system/bin/switch-to-configuration" boot
  sudo "$system/bin/switch-to-configuration" switch

# Same as `rebuild`, with the log rendered by rom (`nom` replacement).
rebuild-rom: snapshot
  #!/usr/bin/env bash
  set -euo pipefail
  system="$(nix-build default.nix -A toplevel --no-out-link --log-format internal-json 2> >(rom >&2))"
  sudo nix-env -p /nix/var/nix/profiles/system --set "$system"
  sudo "$system/bin/switch-to-configuration" boot
  sudo "$system/bin/switch-to-configuration" switch
