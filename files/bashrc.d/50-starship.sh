# starship prompt (modules/modern-tools.nix)
[[ $- == *i* ]] || return 0

if [[ $TERM != "dumb" ]] && command -v starship >/dev/null 2>&1; then
  eval "$(starship init bash --print-full-init)"
fi
