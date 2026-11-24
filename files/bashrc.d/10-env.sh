# Base environment: PATH, EDITOR, XDG. Loaded for every bash, interactive or not.
# GUI sessions get the same variables from the niri session dropin — keep in sync.

case ":${PATH}:" in
  *:"$HOME/.local/bin":*) ;;
  *) PATH="$HOME/.local/bin:$PATH" ;;
esac
case ":${PATH}:" in
  *:"$HOME/AppImages/":*) ;;
  *) PATH="$HOME/AppImages:$PATH" ;;
esac
case ":${PATH}:" in
  *:"$HOME/.local/share/npm/bin":*) ;;
  *) PATH="$HOME/.local/share/npm/bin:$PATH" ;;
esac
case ":${PATH}:" in
  *:"$HOME/.bin":*) ;;
  *) PATH="$HOME/.bin:$PATH" ;;
esac
export PATH

export EDITOR="nvim"
export XDG_CACHE_HOME="$HOME/.cache"
