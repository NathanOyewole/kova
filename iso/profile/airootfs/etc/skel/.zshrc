# KOVA // Branded Zsh defaults
autoload -Uz colors && colors
setopt HIST_IGNORE_DUPS HIST_IGNORE_SPACE HIST_REDUCE_BLANKS SHARE_HISTORY
setopt AUTO_CD
setopt PROMPT_SUBST
HISTFILE="${HISTFILE:-$HOME/.zsh_history}"
HISTSIZE=10000
SAVEHIST=5000

# KOVA monochrome + lime prompt: user@host in a directory, clear git branch.
git_branch() {
    local branch
    branch=$(git branch --show-current 2>/dev/null)
    if [ -n "$branch" ]; then
        printf ' %F{#a3e635} %s%f' "$branch"
    fi
}

PROMPT='%F{#a3e635}%Bkova%f%b %F{#85858d}%n@%m%f %F{#ededed}%~%f$(git_branch)%F{#52525b} %#%f '
RPROMPT='%F{#52525b}%?%f'

alias ll='ls -lh --color=auto'
alias la='ls -lah --color=auto'
alias ..='cd ..'
alias ...='cd ../..'
alias kova-up='kova update'
alias kova-apps='kova report'

if command -v fastfetch >/dev/null 2>&1; then
    fastfetch --logo none 2>/dev/null || true
fi