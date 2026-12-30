#!/bin/bash
# Functions

# copy authy token
auth() {
    mambembe-cli get-token -s "$@" | fzf --reverse -0 -1 | rg -oP 'Token: "\K\d+' | eval "$CLIPCOPY"
}

# cd into dir and list contents
lc() {
    cd "$1" && la
}

# Make directory and cd into it
mcd() {
    mkdir -p -- "$1" && cd -P -- "$1"
}

# kill all tmux sessions
tmux-clean() {
    tmux list-sessions | grep -E -v '\(attached\)$' | while IFS='\n' read line; do
        tmux kill-session -t "${line%%:*}"
    done
}

# Execute command in directory
xin() {
    (cd "${1}" && shift && ${@})
}

# show files which contain a term
grep_open() {
    local editor="$EDITOR"
    if [ "$EDITOR" = "vim" ] || [ "$EDITOR" = "nvim" ]; then
        local editor="$EDITOR +/\"$1\" +'norm! n'"
    fi
    rg -l "$1" | fzf --bind "enter:execute($editor + {})"
}

# check if installed fzf meets a minimum version (e.g. _fzf_at_least 0.77.0)
_fzf_at_least() {
    local required="$1" ver
    ver="$(fzf --version 2>/dev/null | awk '{print $1}')"
    [ -n "$ver" ] || return 1
    [ "$(printf '%s\n%s\n' "$required" "$ver" | sort -V | head -n1)" = "$required" ]
}

# review changed files on this branch
review_changes() {
    local base_branch="${1:-}"

    if [ -z "$base_branch" ]; then
        base_branch=$(git symbolic-ref refs/remotes/origin/HEAD 2>/dev/null | sed 's@^refs/remotes/origin/@@')
        [ -z "$base_branch" ] && base_branch="main"
    fi

    local -a fzf_args=(
        --preview "git diff $base_branch...HEAD -- {} | delta --width \$FZF_PREVIEW_COLUMNS"
        --bind "enter:execute($EDITOR {})"
    )
    if _fzf_at_least "0.77.0"; then
        fzf_args+=(
            --list-border=rounded
            --list-label "  $base_branch...HEAD "
            --preview-window "right:65%:wrap:border-rounded"
            --preview-label "  Diff ($base_branch...HEAD) "
            --preview2 "git log --oneline --color=always $base_branch...HEAD -- {}"
            --preview2-window "30%:wrap:border-rounded"
            --preview2-label " 󰜘 Commits "
            --footer-border=inline
            --footer "󰌑  edit · ^v 󰜘 commits · Esc 󰗼 quit"
            --bind "ctrl-v:toggle-preview2"
        )
    fi

    git diff --name-only "$base_branch"...HEAD | fzf "${fzf_args[@]}"
}

# show staged and unstaged file changes
changed_files() {
    local -a fzf_args=(
        --bind "enter:execute($EDITOR {})"
    )
    if _fzf_at_least "0.77.0"; then
        fzf_args+=(
            --list-border=rounded
            --list-label " 󰊢 Changes "
            --preview "git diff --cached -- {} | delta --width \$FZF_PREVIEW_COLUMNS"
            --preview-window "right:60%:wrap:border-rounded"
            --preview-label "  Staged "
            --preview2 "if git ls-files --others --exclude-standard --error-unmatch -- {} >/dev/null 2>&1; then git diff --no-index -- /dev/null {} 2>/dev/null | delta --width \$FZF_PREVIEW_COLUMNS; else git diff -- {} | delta --width \$FZF_PREVIEW_COLUMNS; fi"
            --preview2-window "45%:wrap:border-rounded"
            --preview2-label "  Unstaged / Untracked "
            --footer-border=inline
            --footer "󰌑  edit · ^v  unstaged · Esc 󰗼 quit"
            --bind "ctrl-v:toggle-preview2"
        )
    else
        fzf_args+=(
            --preview "git diff --cached -- {} | delta --width \$FZF_PREVIEW_COLUMNS && git diff -- {} | \
            delta --width \$FZF_PREVIEW_COLUMNS && git diff --no-index -- /dev/null {} | delta --width \$FZF_PREVIEW_COLUMNS"
        )
    fi

    git -c core.quotepath=false status --short | sed 's/^...//; s/.* -> //; s/^"//; s/"$//' | fzf "${fzf_args[@]}"
}

# Show diff for argument PR number for current repo
pr_diff() {
    gh pr diff "$1" | delta
}

# Show PR files for argument PR number for current repo
pr_files() {
    gh pr diff "$1" --name-only | fzf \
        --bind "enter:execute($EDITOR {})"
}

# edit a binary file in path, useful for editing executables/symlinked scripts
binary_edit() {
    local bin=""
    bin=$(which "$1")
    if [ -z "$bin" ]; then
        echo "Binary not found in path"
        return 1
    fi
    $EDITOR "$bin"
}

lvi() {
    NVIM_APPNAME=lvim2k nvim "$@"
}

# ex - archive extractor
ex() {
    if [ -f "$1" ]; then
        case $1 in
        *.tar.bz2) tar xjf "$1" ;;
        *.tar.gz) tar xzf "$1" ;;
        *.bz2) bunzip2 "$1" ;;
        *.rar) unrar x "$1" ;;
        *.gz) gunzip "$1" ;;
        *.tar) tar xf "$1" ;;
        *.tbz2) tar xjf "$1" ;;
        *.tgz) tar xzf "$1" ;;
        *.zip) unzip "$1" ;;
        *.Z) uncompress "$1" ;;
        *.7z) 7z x "$1" ;;
        *) echo "'$1' cannot be extracted via ex()" ;;
        esac
    else
        echo "'$1' is not a valid file"
    fi
}

# Runs when tab is pressed after ,
_fzf_comprun() {
    local command=$1
    shift

    case "$command" in
    cd) fzf "$@" --preview 'eza -Tl --group-directories-first --icons --git -L 2 --no-user {}' ;;
    nvim) fzf --preview 'bat --color=always --style=numbers --line-range=:500 {}' ;;
    vim) fzf --preview 'bat --color=always --style=numbers --line-range=:500 {}' ;;
    *) fzf "$@" ;;
    esac
}

# colorized man output
man() {
    env \
        LESS_TERMCAP_mb=$(printf "\e[1;31m") \
        LESS_TERMCAP_md=$(printf "\e[1;36m") \
        LESS_TERMCAP_me=$(printf "\e[0m") \
        LESS_TERMCAP_se=$(printf "\e[0m") \
        LESS_TERMCAP_so=$(printf "\e[1;44;33m") \
        LESS_TERMCAP_ue=$(printf "\e[0m") \
        LESS_TERMCAP_us=$(printf "\e[1;32m") \
        PAGER="${commands[less]:-$PAGER}" \
        _NROFF_U=1 \
        PATH="$HOME/bin:$PATH" \
        man "$@"
}

# show colored text
color_text() {
    for code in {000..255}; do
        printf "%s: \033[38;5;%smThis is how your text would look like\033[0m\n" "$code" "$code"
    done
}

# show colors and codes
color_escape() {
    local fgc bgc vals seq0

    printf "Color escapes are %%s\n" "\\e[\${value};...;\${value}m"
    printf "Values 30..37 are \e[33mforeground colors\e[m\n"
    printf "Values 40..47 are \e[43mbackground colors\e[m\n"
    printf "Value  1 gives a  \e[1mbold-faced look\e[m\n\n"

    for fgc in {30..37}; do
        for bgc in {40..47}; do
            vals="${fgc};${bgc}"
            seq0="\e[${vals}m"

            printf "  %-9s" "${vals}"
            printf " ${seq0}TEXT\e[m"
            printf " \e[${vals};1mBOLD\e[m"
        done
        echo
    done
}

fancy-ctrl-z() {
    if [[ $#BUFFER -eq 0 ]]; then
        BUFFER="fg"
        zle accept-line -w
    else
        zle push-input -w
        zle clear-screen -w
    fi
}

_git_run_on_files() {
    local source_type="$1" pattern="$2"
    shift 2
    local files
    if [ "$source_type" = "diff" ]; then
        files=$(git diff --name-only main 2>/dev/null)
    else
        files=$(git ls-files --modified --others --exclude-standard 2>/dev/null)
    fi
    files=$(echo "$files" | grep -E "$pattern" | grep -v "schema.rb")
    if [ -n "$files" ]; then
        echo "$files" | xargs "$@"
    fi
}

eslx() { _git_run_on_files diff "\.(js|jsx|ts|tsx)$" yarn eslint --fix "$@"; }
eslc() { _git_run_on_files modified "\.(js|jsx|ts|tsx)$" yarn eslint --fix "$@"; }

jstx() { _git_run_on_files diff "\.test\.(js|jsx|ts|tsx)$" yarn jest --silent "$@"; }
jstc() { _git_run_on_files modified "\.test\.(js|jsx|ts|tsx)$" yarn jest --silent "$@"; }

rcpx() { _git_run_on_files diff "\.(rb|rake)$" bundle exec rubocop -A "$@"; }
rcpc() { _git_run_on_files modified "\.(rb|rake)$" bundle exec rubocop -A "$@"; }

rspx() { _git_run_on_files diff "_spec\.rb$" bundle exec rspec "$@"; }
rspc() { _git_run_on_files modified "_spec\.rb$" bundle exec rspec "$@"; }

plz() {
    sudo $(fc -ln -1)
}

search() {
    fzf --disabled --ansi --query "$1" \
        --bind "change:reload(rg --color=always --line-number --no-heading --smart-case {q} || true)" </dev/null
}
