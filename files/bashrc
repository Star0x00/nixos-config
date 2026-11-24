# ~/.bashrc — loads one snippet per feature from ~/.bashrc.d/.
#
# Each snippet is linked by the module that provides the feature (see
# modules/*.nix), so enabling/disabling a module adds/removes its shell setup.
# Numeric prefixes fix the order; snippets that only make sense interactively
# guard themselves with `[[ $- == *i* ]] || return 0`.
for __bashrc_snippet in "$HOME"/.bashrc.d/*.sh; do
  [ -r "$__bashrc_snippet" ] && . "$__bashrc_snippet"
done
unset __bashrc_snippet
