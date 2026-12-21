# zoxide (modules/modern-tools.nix)
[[ $- == *i* ]] || return 0

if command -v zoxide >/dev/null 2>&1; then
  eval "$(zoxide init bash)"
fi
