# KOVA // Branded Zsh defaults — thin stub
# This file is sourced at login and delegates to packaged logic under /usr/share/kova/zsh/.
# Updates to the prompt/colors apply immediately on `pacman -Syu` without .pacnew conflicts.

# Source packaged Zsh theme and git branch function
if [ -f /usr/share/kova/zsh/theme ]; then
    source /usr/share/kova/zsh/theme
fi

if [ -f /usr/share/kova/zsh/git ]; then
    source /usr/share/kova/zsh/git
fi

# User aliases (these are short and stable, so we keep them here)
alias ll='ls -lh --color=auto'
alias la='ls -lah --color=auto'
alias ..='cd ..'
alias ...='cd ../..'
alias kova-up='kova update'
alias kova-apps='kova report'

# Fastfetch (if available)
if command -v fastfetch >/dev/null 2>&1; then
    fastfetch --logo none 2>/dev/null || true
fi