# Interactive shells only
case $- in
    *i*) ;;
      *) return ;;
esac


# Environment and PATH
# --------------------

export EDITOR="vim"
export BAT_THEME="ansi"

# Prepend a directory to PATH if it exists and isn't already present
pathadd() {
    if [[ -d "$1" && ":$PATH:" != *":$1:"* ]]; then
        PATH="$1${PATH:+":$PATH"}"
    fi
}

pathadd "$HOME/bin"
pathadd "$HOME/.local/bin"
pathadd "$HOME/go/bin"
pathadd "$HOME/.rustel/bin"

# Added by Kiri: its docker and kiri commands (kiri setup --uninstall removes this)
case ":$PATH:" in *":$HOME/.kiri/bin:"*) ;; *) export PATH="$PATH:$HOME/.kiri/bin" ;; esac

# Rust
[[ -r "$HOME/.cargo/env" ]] && source "$HOME/.cargo/env"

# Homebrew
# --------

export HOMEBREW_NO_AUTO_UPDATE=1
export HOMEBREW_NO_ANALYTICS=1

eval "$(/opt/homebrew/bin/brew shellenv)"

# Locales and colors
# ------------------

export LC_ALL=en_US.UTF-8
export LANG=en_US.UTF-8
export LANGUAGE=en_US.UTF-8

export CLICOLOR=1
export LSCOLORS=ExFxBxDxCxegedabagacad

# Archey
[[ -z "$REC_LOG" ]] && archey -l retro

# Shell/terminal options
# ----------------------

shopt -s autocd      # Implicit cd
shopt -s cdspell     # Correct minor directory spelling errors
shopt -s dirspell    # Correct spelling errors during completion
shopt -s globstar    # Recursive globbing

# Disable Ctrl-W's terminal handling (configured in inputrc)
stty werase undef

# History
# -------

HISTCONTROL="erasedups:ignoreboth"
HISTIGNORE="&:[ ]*:exit:ls:bg:fg:history"

shopt -s cmdhist
shopt -s histappend

HISTSIZE=500000
HISTFILESIZE=100000
HISTTIMEFORMAT='%F %T '

# Append new history entries after each command, avoiding duplicate hooks
if [[ ";$PROMPT_COMMAND;" != *"history -a;"* ]]; then
    PROMPT_COMMAND="${PROMPT_COMMAND:+$PROMPT_COMMAND; }history -a"
fi


# Prompt
# ------

export GITAWAREPROMPT="$HOME/bin/git-aware-prompt"

# Initialize the Git prompt only once to avoid duplicate hooks
if [[ -r "$GITAWAREPROMPT/main.sh" ]]; then
    if [[ ";$PROMPT_COMMAND;" != *"find_git_branch; find_git_dirty;"* ]]; then
        source "$GITAWAREPROMPT/main.sh"
    fi
    export PS1="\[\033[33;1m\]\W\[\033[m\]\[$txtcyn\]\$git_branch\[$txtred\]\$git_dirty\[$txtrst\]$ "
fi


# Completions
# -----------

[[ -r /opt/homebrew/etc/profile.d/bash_completion.sh ]] && . /opt/homebrew/etc/profile.d/bash_completion.sh

for file in "$HOME"/bin/completions/*.bash; do
    [[ -r "$file" ]] && source "$file"
done

unset file


# Integrations
# ------------

[[ -r "$HOME/.fzf.bash" ]] && source "$HOME/.fzf.bash"
[[ -r "$HOME/.aliases" ]] && source "$HOME/.aliases"

# Ctrl-G: fuzzy directory navigation
bind '"\C-g": "\ec"'

# Functions
# ---------

# Get last command (https://unix.stackexchange.com/a/38075/63527)
getlast() {
    fc -ln "$1" "$1" | sed '1s/^[[:space:]]*//'
}

# Copy a file to the macOS clipboard
fcopy() {
    osascript -e "set the clipboard to (POSIX file \"$(realpath "$1")\")"
}

# send books to my old jailbroken kindle via ssh
kindle-send() {
    scp -O "$@" kindle:/mnt/us/documents/ &&
        # this forces a refresh after the transfer
        ssh kindle 'dbus-send --system /default com.lab126.powerd.resuming int32:1'
}

# rec: record this terminal session to ~/terminal-logs
# Usage: rec            -> 20261214-093012.log
#        rec vpn-debug  -> 20261214-093012-vpn-debug.log
#        rec status     -> is this tab recording? lists all active recordings
rec() {
  local dir="$HOME/terminal-logs"

  if [ "$1" = "status" ]; then
    if [ -n "$REC_LOG" ]; then
      echo "This tab: recording to $REC_LOG"
    else
      echo "This tab: not recording"
    fi
    local active
    active=$(ps -axo command= | grep "[s]cript -F $dir/" | awk '{print "  " $NF}')
    if [ -n "$active" ]; then
      echo "All active recordings:"
      echo "$active"
    fi
    return 0
  fi

  if [ -n "$REC_LOG" ]; then
    echo "Already recording to $REC_LOG"
    return 1
  fi
  mkdir -p "$dir"
  local file="$dir/$(date +%Y%m%d-%H%M%S)${1:+-$1}.log"
  echo "Recording to $file (type 'exit' to stop)"
  REC_LOG="$file" script -F "$file"
}

# fixsize: update the terminal size inside a `rec` session after resizing
fixsize() {
  local _ rows cols
  IFS='[;' read -rs -d R -t 1 -p $'\e7\e[999;999H\e[6n\e8' _ rows cols </dev/tty
  [ -n "$cols" ] && stty rows "$rows" cols "$cols"
}

# Inside a rec session only
if [[ -n "$REC_LOG" ]]; then
  # Synchronize terminal dimensions without duplicating the hook
  if [[ ";$PROMPT_COMMAND;" != *"fixsize;"* ]]; then
    PROMPT_COMMAND="fixsize; $PROMPT_COMMAND"
  fi

  # Recording indicator: a red ● at the start of the prompt, so it's obvious
  # this tab is being logged to ~/terminal-logs (and readable by an AI).
  # \[ \] mark the color codes as invisible, so bash measures the prompt correctly.
  if [[ "$PS1" != *"●"* ]]; then
    PS1="\[\e[31m\]●\[\e[m\] $PS1"
  fi
fi
