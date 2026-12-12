# Homebrew (gladsheim-brew): its tools come AFTER the system's on the PATH,
# so a brew-installed python, curl … never replaces the image's own.
if [ -x /home/linuxbrew/.linuxbrew/bin/brew ]; then
    export HOMEBREW_PREFIX=/home/linuxbrew/.linuxbrew
    export HOMEBREW_CELLAR=/home/linuxbrew/.linuxbrew/Cellar
    export HOMEBREW_REPOSITORY=/home/linuxbrew/.linuxbrew/Homebrew
    export HOMEBREW_NO_ENV_HINTS=1
    case ":${PATH}:" in
        *:/home/linuxbrew/.linuxbrew/bin:*) ;;
        *) PATH="${PATH}:/home/linuxbrew/.linuxbrew/bin:/home/linuxbrew/.linuxbrew/sbin" ;;
    esac
    export PATH
    export MANPATH="${MANPATH:-}:/home/linuxbrew/.linuxbrew/share/man"
    export INFOPATH="${INFOPATH:-}:/home/linuxbrew/.linuxbrew/share/info"
fi
