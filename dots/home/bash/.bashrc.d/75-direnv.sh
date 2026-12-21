# direnv-instant: non-blocking direnv (github:Mic92/direnv-instant).
# It replaces direnv's own hook — do not eval both. The daemon runs direnv in the
# background, applies a cached environment instantly, and opens a multiplexer
# pane when evaluation is slow.
#
# Loaded as 75-* on purpose: starship/zoxide (50-65) rewrite PROMPT_COMMAND and
# would drop the hook if it were installed earlier.
[[ $- == *i* ]] || return 0

if command -v direnv-instant >/dev/null 2>&1; then
  eval "$(direnv-instant hook bash)"
fi
