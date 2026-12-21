# login banner (modules/modern-tools.nix). Last snippet on purpose.
[[ $- == *i* ]] || return 0

if command -v microfetch >/dev/null 2>&1; then
  microfetch
fi
