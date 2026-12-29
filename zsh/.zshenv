# API keys globales (todos los zsh, incluidos no interactivos)
[ -f "$HOME/.api-keys.sh" ] && source "$HOME/.api-keys.sh"

# .zshenv
export ZSH="$HOME/.oh-my-zsh"
export PATH="$HOME/bin:$HOME/.local/bin:$HOME/.npm-global/bin:$PATH"

export TERMINAL=kitty
# En Plasma el tema Qt lo maneja KDE; no forzar gtk3.
# export QT_QPA_PLATFORMTHEME=gtk3

# API keys: se cargan en .zshenv (corre en TODOS los zsh, incluido 'zsh -c'
# de lazygit) para que oco/opencommit y otras herramientas de IA las vean
# sin depender de .zshrc (que solo corre en shells interactivos).
if [ -f "$HOME/.api-keys.sh" ]; then
  source "$HOME/.api-keys.sh"
fi
if [ -r "$HOME/.cargo/env" ]; then
  . "$HOME/.cargo/env"
fi
