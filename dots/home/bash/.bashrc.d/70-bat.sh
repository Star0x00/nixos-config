# bat as a `--help` pager (modules/modern-tools.nix)
[[ $- == *i* ]] || return 0

if command -v bat >/dev/null 2>&1; then
  help() {
    "$@" --help 2>&1 | bat --plain --language=help
}
fi
