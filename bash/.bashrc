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

# Platform-specific configuration
# -------------------------------

if [[ "$OSTYPE" == darwin* ]]; then
    [[ -r "$HOME/.bashrc.macos" ]] && source "$HOME/.bashrc.macos"
elif [[ "$OSTYPE" == linux-gnu* ]]; then
    [[ -r "$HOME/.bashrc.linux-gnu" ]] && source "$HOME/.bashrc.linux-gnu"
fi

# Shell options
# -------------

shopt -s autocd      # Implicit cd
shopt -s cdspell     # Correct minor directory spelling errors
shopt -s dirspell    # Correct spelling errors during completion
shopt -s globstar    # Recursive globbing


# History
# -------

HISTCONTROL="erasedups:ignoreboth"
HISTIGNORE="&:[ ]*:exit:ls:bg:fg:history"

shopt -s cmdhist
shopt -s histappend

HISTSIZE=500000
HISTFILESIZE=100000
HISTTIMEFORMAT='%F %T '

# Write history after each command
PROMPT_COMMAND="${PROMPT_COMMAND:+$PROMPT_COMMAND ;} history -a"


# Prompt
# ------

export GITAWAREPROMPT="$HOME/bin/git-aware-prompt"

if [[ -r "$GITAWAREPROMPT/main.sh" ]]; then
    source "$GITAWAREPROMPT/main.sh"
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
[[ -r "$HOME/.beets" ]] && source "$HOME/.beets"

# Ctrl-G: fuzzy directory navigation
bind '"\C-g": "\ec"'

# Added by OrbStack: command-line tools and integration
# This won't be added again if you remove it.
source ~/.orbstack/shell/init.bash 2>/dev/null || :

# Functions
# ---------

# Simple calculator
calc() {
    local result=""
    result="$(printf "scale=10;$*\n" | bc --mathlib | tr -d '\\\n')"

    if [[ "$result" == *.* ]]; then
        printf '%s' "$result" |
            sed -e 's/^\./0./' \
                -e 's/^-\./-0./' \
                -e 's/0*$//;s/\.$//'
    else
        printf '%s' "$result"
    fi

    printf '\n'
}

# send books to my old jailbroken kindle via ssh
kindle-send() {
    scp -O "$@" kindle:/mnt/us/documents/ &&
        # this forces a refresh after the transfer
        ssh kindle 'dbus-send --system /default com.lab126.powerd.resuming int32:1'
}

# rclone stats
rclone-status() (
    local interval=0.25
    local previous=-1 last_time=0 rate=0 frame=0 lines=0
    local bytes completed errors cached uploading queued
    local core vfs now status graph peak sample output
    local -a history=() bars=(▁ ▂ ▃ ▄ ▅ ▆ ▇ █)
    local -a spin=(⠋ ⠙ ⠹ ⠸ ⠼ ⠴ ⠦ ⠧ ⠇ ⠏)

    local R=$'\e[0m' B=$'\e[1m' D=$'\e[2m'
    local G=$'\e[32m' Y=$'\e[33m' C=$'\e[36m' E=$'\e[31m'

    human() {
        awk -v n="$1" 'BEGIN {
            split("B KB MB GB TB", u); i=1
            while (n>=1024 && i<5) {n/=1024; i++}
            printf "%.2f %s", n, u[i]
        }'
    }

    trap 'exit 0' INT TERM
    trap 'printf "\e[0m\e[?25h\n"' EXIT
    printf '\e[?25l'

    while true; do
        core=$(rclone rc core/stats 2>/dev/null) || exit 1
        vfs=$(rclone rc vfs/stats 2>/dev/null) || exit 1

        read -r bytes completed errors < <(
            jq -r '[.bytes,.transfers,.errors]|@tsv' <<< "$core"
        )
        read -r cached uploading queued < <(
            jq -r '.diskCache|[.bytesUsed,.uploadsInProgress,.uploadsQueued]|@tsv' <<< "$vfs"
        )

        now=${EPOCHREALTIME/./}
        rate=0
        if (( previous>=0 && bytes>=previous && now>last_time )); then
            rate=$(( (bytes-previous)*1000000/(now-last_time) ))
        fi
        previous=$bytes last_time=$now

        history+=("$rate")
        (( ${#history[@]}>24 )) && history=("${history[@]:1}")
        peak=1 graph=""
        for sample in "${history[@]}"; do
            (( sample>peak )) && peak=$sample
        done
        for sample in "${history[@]}"; do
            graph+=${bars[$((sample*7/peak))]}
        done

        if (( errors )); then
            status="${E}● ERRORS"
        elif (( uploading )); then
            status="${C}${spin[$((frame++%10))]} UPLOADING"
        elif (( queued )); then
            status="${Y}◷ WAITING"
        else
            status="${G}● IDLE"
        fi

        output=$(cat <<EOF
${D}╭─${R} ${B}RCLONE STATUS${R} ${D}────── $(date +%H:%M:%S)${R}
${D}│${R}
${D}│${R}  ${B}${status}${R}
${D}│${R}
${D}│${R}  Transferred    $(human "$bytes")
${D}│${R}  Speed          ${C}$(human "$rate")/s${R}
${D}│${R}  Throughput     ${C}${graph}${R}
${D}│${R}  Completed      $completed files
${D}│${R}  Errors         $errors
${D}│${R}
${D}│${R}  ${B}VFS CACHE${R}
${D}│${R}  Cached         $(human "$cached")
${D}│${R}  Uploading      $uploading
${D}│${R}  Queued         $queued
${D}│${R}
${D}╰─ Ctrl-C to exit${R}
EOF
        )

        (( lines )) && printf '\e[%dA\e[J' "$lines"
        printf '%s\n' "$output"
        lines=16
        sleep "$interval"
    done
)

# Disable Ctrl-W's terminal handling (configured in inputrc)
stty werase undef

