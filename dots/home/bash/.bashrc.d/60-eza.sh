# eza replaces ls (modules/modern-tools.nix)
[[ $- == *i* ]] || return 0

alias ls='eza --icons --group-directories-first'
alias ll='eza -lh --icons --group-directories-first --git'
alias la='eza -lah --icons --group-directories-first --git'
alias lt='eza --tree --level=2 --icons'
alias tree='eza --tree --icons --group-directories-first'
alias ssh='ghostty +ssh --'
