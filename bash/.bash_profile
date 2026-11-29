# The following lines were added by Docker Desktop to add commands to your PATH.
export PATH="$PATH:/Users/jonathan/.docker/bin"
# End of Docker Desktop section.

# Displays current Git branch, if there is one
parse-git-branch() {
	git branch 2>/dev/null | sed -e '/^[^*]/d' -e 's/* \(.*\)/  [\1] /'
}

# iPhone backup location
# `cd` to iPhone backup location (needs Full Disk Access)
export IPHONE_BACKUP_DIRECTORY='~/Library/Application Support/MobileSync/Backup'

# Add common bin locations
export PATH="$HOME/.local/bin:$PATH"

# Golang
export GOPATH=$HOME/go
export PATH="$GOPATH/bin:$PATH"

# Java
# Pin JAVA_HOME so the CLI uses the same runtime as VS Code.
# Bump the -v when the pinned JDK changes; it falls back to the newest one.
if [ -x '/usr/libexec/java_home' ]; then
	export JAVA_HOME="$(/usr/libexec/java_home -v 21 2>/dev/null || /usr/libexec/java_home 2>/dev/null)"
fi

# Add Homebrew to path
if [ -d "/opt/homebrew/bin" ]; then
	eval "$(/opt/homebrew/bin/brew shellenv)"
fi

# Add `code` to path
# https://code.visualstudio.com/docs/setup/mac
if [ -d '/Applications/Visual Studio Code.app' ]; then
	export PATH="/Applications/Visual Studio Code.app/Contents/Resources/app/bin:$PATH"
fi

# This stuff is only needed in interactive shells
if [[ $- == *i* ]]; then
	# Add git completion
	# https://medium.com/fusionqa/autocomplete-git-commands-and-branch-names-in-terminal-on-mac-os-x-4e0beac0388a
	if [ -f "$HOME/.dotfiles/git/git-completion.bash" ]; then
		. "$HOME/.dotfiles/git/git-completion.bash"
	fi

	# Case-insensitive globbing (used in pathname expansion)
	shopt -s nocaseglob

	# Append to the Bash history file, rather than overwriting it
	shopt -s histappend

	# Omit duplicates from bash history and commands that begin with a space
	export HISTCONTROL='erasedups:ignoreboth'

	# Save multi-line commands as one command
	shopt -s cmdhist

	# Huge history. Doesn't appear to slow things down, so why not?
	export HISTSIZE=50000
	export HISTFILESIZE=50000

	# Don't record some commands
	export HISTIGNORE="&:[ ]*:exit:ls:bg:fg:history:clear:c"

	# Auto-correct typo-s in path names when using `cd`
	shopt -s cdspell

	# Perform file completion in a case insensitive fashion
	bind 'set completion-ignore-case on'

	# Treat hyphens and underscores as equivalent
	bind 'set completion-map-case on'

	# Display matches for ambiguous patterns at first tab press
	bind 'set show-all-if-ambiguous on'

	# Immediately add a trailing slash when autocompleting symlinks to directories
	bind 'set mark-symlinked-directories on'

	# Add tab completion for SSH hostnames based on ~/.ssh/config, ignoring wildcards
	[ -e "$HOME/.ssh/config" ] && complete -o "default" -o "nospace" -W "$(awk '/^Host/ && !/[?*]/ {for(i=2;i<=NF;i++) print $i}' ~/.ssh/config)" scp sftp ssh

	# Colorize git branch and current directory in the command prompt
	export PS1="\[$(tput bold)\]\[\033[31m\]→ \[\033[0m\]\[\033[30;105m\]\$(parse-git-branch)\[\033[0m\]\[$(tput bold)\]\[\033[36m\] \W\[\033[0m\] \[\033[2m\]$\[\033[0m\] "

	# Change the title of the Bash terminal to show the User@Hostname connection
	PROMPT_COMMAND='echo -ne "\033]0;${USER}@${HOSTNAME}\007"'
fi

# Hide the annoying Bash/Zsh deprecation warning
# export BASH_SILENCE_DEPRECATION_WARNING=1

# Prefer US English and use UTF-8
export LANG='en_US.UTF-8'
export LC_ALL='en_US.UTF-8'

# Enable some Bash 4 features when possible. The system Bash on macOS is still
# 3.2 and doesn't know these, so swallow the failure: `new-computer.sh` sources
# this file under `set -e` before Homebrew's Bash 5 exists.
shopt -s autocd globstar 2>/dev/null || true

# Default editor. `vim` works everywhere (including over SSH, where there is no
# GUI); VS Code takes over as VISUAL only when running locally.
export EDITOR='vim'
if [ -z "${SSH_CONNECTION:-}" ] && [ -z "${SSH_TTY:-}" ]; then
	export VISUAL='code --wait'
else
	export VISUAL="$EDITOR"
fi

# Don't prompt for merge_msg in Git
export GIT_MERGE_AUTOEDIT=no

# Add machine-specific environment variables and secrets
if [ -f "$HOME/.dotfiles/bash/env.sh" ]; then
	source "$HOME/.dotfiles/bash/env.sh"
fi

# Add aliases
if [[ -f "$HOME/.dotfiles/bash/aliases.sh" && $- == *i* ]]; then
	source "$HOME/.dotfiles/bash/aliases.sh"
fi

# Add functions. These are interactive helpers, so load them on the same terms
# as the aliases above. Scripts that need one (new-computer.sh wants `link`)
# source functions.sh directly.
if [[ -f "$HOME/.dotfiles/bash/functions.sh" && $- == *i* ]]; then
	source "$HOME/.dotfiles/bash/functions.sh"
fi

# Show a random quote at Bash startup. : )
if [[ $- == *i* ]] && [ "${SHOW_QUOTE:-}" = "true" ] && [ -x "$(command -v gshuf)" ]; then
	gshuf -n 1 "$HOME/.dotfiles/bash/quotes.txt"
fi

# Load .bashrc (installers often append PATH exports there, and macOS Terminal
# starts login shells which would otherwise skip it)
if [ -f "$HOME/.bashrc" ]; then
	source "$HOME/.bashrc"
fi

# >>> opsutils shell helpers >>>
ops() {
	case "$1" in
	on) source "/Users/jonathan.bell/code/opsutils/.venv/bin/activate" ;;
	off) deactivate ;;
	*) echo "usage: ops on|off" ;;
	esac
}

opsutils() {
	source "/Users/jonathan.bell/code/opsutils/.venv/bin/activate"
	command opsutils "$@"
}

opstf() {
	source "/Users/jonathan.bell/code/opsutils/.venv/bin/activate"
	command opstf "$@"
}

opseu() {
	source "/Users/jonathan.bell/code/opsutils/.venv/bin/activate"
	command opseu "$@"
}
# <<< opsutils shell helpers <<<
