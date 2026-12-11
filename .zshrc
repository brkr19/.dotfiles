#!/usr/bin/env zsh

export DOTFILES=$HOME/.dotfiles
export INCLUDES=$DOTFILES/zsh-plugins
export TMUX_AUTO_ATTACH=1
export PIPX_HOME=/tools/pipx
export PIPX_BIN_DIR=/tools/pipx/bin

# Source Files
source $DOTFILES/aliases
source $DOTFILES/variables

if [[ -f $HOME/.zshrc_local ]]; then
    source $HOME/.zshrc_local
fi

ZSH_SYNTAX_HIGHLIGHTING=$INCLUDES/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
ZSH_COMPLETIONS=$INCLUDES/zsh-completions/zsh-completions.plugin.zsh
ZSH_HISTORY_SUBSTRING_SEARCH=$INCLUDES/zsh-history-substring-search/zsh-history-substring-search.zsh

PLUGINS=(
    $ZSH_SYNTAX_HIGHLIGHTING
    $ZSH_COMPLETIONS
    $ZSH_HISTORY_SUBSTRING_SEARCH
)


for plugin in $PLUGINS; do
    if [[ -f $plugin ]]; then
        source $plugin
    fi
done


# History Settings
HISTFILE=$HOME/.zsh_history
HISTSIZE=10000
SAVEHIST=10000

# Highlight Settings
zle_highlight+=(paste:none)

# Completion Settings
zstyle ':completion:*' menu select
zstyle ':completion:*' completer _complete
zstyle ':completion:*' matcher-list '' 'm:{[:lower:][:upper:]}={[:upper:][:lower:]}' '+l:|=* r:|=*'
zstyle ':completion:*' list-colors ${(s.:.)LS_COLORS}


# Set Paths
PATH=$PATH:~/.local/bin:/usr/sbin:~/go/bin:$PIPX_BIN_DIR
GOPATH=~/go


# ZSH settings
# Docker CLI completions (Docker Desktop on macOS)
[[ -d $HOME/.docker/completions ]] && fpath=($HOME/.docker/completions $fpath)

# Run compinit once. Do the full check and rebuild only when the dump is over
# 24 hours old; otherwise load the cached dump.
autoload -Uz compinit
ZCOMPDUMP=${ZDOTDIR:-$HOME}/.zcompdump
_stale_dump=( $ZCOMPDUMP(N.mh+24) )
if (( $#_stale_dump )); then
  compinit -d $ZCOMPDUMP && touch $ZCOMPDUMP
else
  compinit -C -d $ZCOMPDUMP
fi
unset _stale_dump
zmodload -i zsh/complist

unsetopt menu_complete
unsetopt flowcontrol

setopt prompt_subst
setopt always_to_end
setopt append_history
setopt auto_menu
setopt complete_in_word
setopt extended_history
setopt hist_expire_dups_first
setopt hist_ignore_dups
setopt hist_ignore_space
setopt hist_verify
setopt inc_append_history
setopt interactivecomments
setopt share_history

bindkey -v
bindkey '^a' beginning-of-line
bindkey '^e' end-of-line
bindkey "^r" history-incremental-pattern-search-backward
bindkey -M vicmd 'k' history-substring-search-up
bindkey -M vicmd 'j' history-substring-search-down
bindkey '^[[A' history-substring-search-up
bindkey '^[[B' history-substring-search-down

# Wait up to 100ms for the rest of a key sequence. At 10ms (KEYTIMEOUT=1),
# the bracketed paste end sequence (\e[201~) can arrive split over SSH: the \e
# switches to vi command mode and the ~ toggles the case of the last character.
export KEYTIMEOUT=10

# Prompts
PROMPT_EOL_MARK=''
PROMPT='%B%F{202}[%F{255}%~%F{202}] %F{117}%(!.#.$)%f%b '

precmd() {
  NEWLINE=$'\n'
  ONELINE='%B%F{202}[%F{254}%~%F{202}] %F{117}%(!.#.$)%f%b '
  TWOLINE='%B%F{202}┌──[%F{254}%~%F{202}] ${NEWLINE}└─ %F{117}%(!.#.$)%f%b '

  if [[ -n "$PROMPT_LINE_OVERRIDE" ]]; then
    if [[ "$PROMPT_LINE_OVERRIDE" -eq 1 ]]; then
      PROMPT="$ONELINE"
    elif [[ "$PROMPT_LINE_OVERRIDE" -eq 2 ]]; then
      PROMPT="$TWOLINE"
    fi
  else 
    PROMPT="$TWOLINE"
  fi


  if [[ -n "$PRINT_CMD_DTM" ]]; then
    echo && print -P %F{250}$(date -Iseconds)%f && echo
  fi
}

# Load nvm without resolving the default version (nvm_auto takes ~700ms), then
# put the newest installed Node on PATH. "nvm use" still works as normal.
export NVM_DIR=~/.nvm
if [[ -s "$NVM_DIR/nvm.sh" ]]; then
  . "$NVM_DIR/nvm.sh" --no-use
  _nvm_nodes=( $NVM_DIR/versions/node/v*(N/nOn) )
  (( $#_nvm_nodes )) && PATH=$_nvm_nodes[1]/bin:$PATH
  unset _nvm_nodes
fi

# Show percentage during 'less' command
export LESS='eFRX -Pslines %lt-%lb (%Pb\%) file %f'

export TERM=xterm-256color
[ -n "$TMUX" ] && export TERM=screen-256color

# An apt upgrade replaces /usr/bin/tmux while a long-lived server keeps running
# the old binary, and the new client can then fail to attach ("open terminal
# failed: not a terminal"). The old binary stays runnable as /proc/<pid>/exe
# for as long as that server lives, so talk to the server with it. With no
# server, or an up-to-date one, this is plain tmux. Never kills anything: run
# `tmux kill-server` yourself to move to the new version.

# PID of the default-socket server if its binary has been replaced, else fails.
_tmux_stale_server() {
  local pid exe
  if [[ -n $TMUX ]]; then
    pid=${${TMUX#*,}%%,*}
  else
    pid=$(command tmux display-message -p '#{pid}' 2>/dev/null)
    if [[ -z $pid ]]; then
      local -a servers=(${(f)"$(pgrep -u $UID -x 'tmux: server')"})
      (( ${#servers} == 1 )) && pid=$servers[1]
    fi
  fi
  [[ -n $pid ]] && exe=$(readlink /proc/$pid/exe 2>/dev/null) && [[ $exe == *' (deleted)' ]] && echo $pid
}

tmux() {
  local pid
  if pid=$(_tmux_stale_server); then
    /proc/$pid/exe "$@"
  else
    command tmux "$@"
  fi
}

if [ -z "$TMUX" ]; then
  # Printed here, it's hidden once tmux attaches (it shows again on detach),
  # so the attach below also puts it in the status line.
  unset _tmux_notice
  if _tmux_pid=$(_tmux_stale_server); then
    _tmux_notice="Old tmux: your server runs $(/proc/$_tmux_pid/exe -V), installed is $(command tmux -V). Run 'tmux kill-server' when you can lose these sessions."
    echo "tmux: your server (pid $_tmux_pid) runs $(/proc/$_tmux_pid/exe -V), replaced by $(command tmux -V)."
    echo "      Attaching with the old version. Run 'tmux kill-server' when you can lose these sessions."
  fi
  unset _tmux_pid

  DEFAULT_TMUX_SESSION=default

  # Create a new default session if one doesn't exist
  if ! tmux has -t $DEFAULT_TMUX_SESSION 2>/dev/null; then
    tmux new -d -t $DEFAULT_TMUX_SESSION
  fi

  # Create a new project session if one doesn't exist
  if [ -n "$PROJECTNAME" ]; then
    DEFAULT_TMUX_SESSION=$PROJECTNAME

    if ! tmux has -t "$PROJECTNAME" 2>/dev/null; then
      tmux new -d -t $PROJECTNAME
    fi
  fi

  # Connect to a session automatically
  if [ -n "$TMUX_AUTO_ATTACH" ]; then
    if [ -n "$_tmux_notice" ]; then
      tmux a -t $DEFAULT_TMUX_SESSION \; display-message -d 10000 "$_tmux_notice"
    else
      tmux a -t $DEFAULT_TMUX_SESSION
    fi
  fi
  unset _tmux_notice
fi

if [ -n "$TMUX" ]; then
  export TERM=screen-256color

  unset TMUX_SESSIONS
  declare -a TMUX_SESSIONS

  for session in $(tmux ls -F "#{session_name}"); do
    TMUX_SESSIONS+=( $session )
  done
  unset session

  if [ $(tmux list-windows | wc -l) -eq "1" ] && [ $(tmux list-panes | wc -l) -eq "1" ]; then
    tput setaf 117

    echo
    tput setaf 202
    echo "--------------------------------------------------"
    tput setaf 117
    tput bold
    echo "Active TMUX Sessions"
    tput bold
    for session in "${TMUX_SESSIONS[@]}"; do
      echo " $(tput setaf 202)/$(tput setaf 117) $session"
    done
    unset session
    echo

    if [ -n "$TMUX_AUTO_ATTACH" ]; then
      echo "Disable auto-TMUX by adding to ~/.zshrc_local:"
      echo "  unset TMUX_AUTO_ATTACH" 
    fi

    tput setaf 202
    echo "--------------------------------------------------"
    tput setaf 117
    echo

    tput sgr0
  fi
fi

[ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"  # This loads nvm bash_completion
