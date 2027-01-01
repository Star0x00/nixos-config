$env.config.buffer_editor = "nvim"
$env.config.show_banner = false

$env.LANG = "en_US.UTF-8"

# rmx prefix-key popup: fzf-based session picker.
$env.RMX_POPUP = "rmx-select"

# Shell-relevant env only.
# Compositor-agnostic GUI vars (TERMINFO_DIRS, XCURSOR_*, BROWSER, EDITOR,
# MOZ_ENABLE_WAYLAND, ...) come from the niri session
# and inherited from the systemd user session. Wayland/compositor-specific vars
# (QT_QPA_PLATFORM, GDK_BACKEND, WLR_RENDERER, ...) are set by the compositor's
# own config, not globally — they break Plasma's KWin startup.
load-env {
  PATH: (
    $env.PATH
    | prepend $"($env.HOME)/.bin"
    | prepend $"($env.HOME)/.local/share/mise/shims"
    | prepend $"($env.HOME)/.local/share/npm/bin"
    | prepend $"($env.HOME)/.local/bin"
    | append "/usr/local/bin"
    | append "/usr/bin"
    | append "/bin"
    | append "/home/linuxbrew/.linuxbrew/bin/"
    | append "/home/qwerhyy/.zvm/bin"
    | append "/home/qwerhyy/.pixi/bin"
    | append "/home/qwerhyy/.minimax-code/bin/"
    | str join ":"
  )
  EDITOR: "nvim"
  HOME: "/home/qwerhyy"
  XDG_CACHE_HOME: "/home/qwerhyy/.cache"
  # pig (PiG, the Go port of pi) keeps its own config root; without this it uses ~/.pig
  PIG_HOME: "/home/qwerhyy/.config/pig"

  XMODIFIERS: "@im=fcitx"
  INPUT_METHOD: "fcitx"

  SSH_AUTH_SOCK: $"($env.XDG_RUNTIME_DIR)/ssh-agent"
}

# API keys from pass (first line of each entry) for fx: provider auth + Exa MCP.
if (which pass | is-not-empty) {
  let keys = [
    { var: "DEEPSEEK_API_KEY", entry: "api/deepseek" }
    { var: "EXA_API_KEY", entry: "api/exa" }
    # Fine-grained PAT for every tool that wants a token: gh, mise, curl, ...
    # gh prefers GITHUB_TOKEN over its stored OAuth token, so gh runs on it too.
    # Known gaps: Gists API (fine-grained PATs can't use it, 404) and Notifications
    # (no permission, 403).
    { var: "GITHUB_TOKEN", entry: "api/github" }
  ]
  for k in $keys {
    let value = ((do -i { pass show $k.entry | lines | first }) | default "")
    if ($value | is-not-empty) { load-env {($k.var): $value} }
  }
}

# LLM keys from sops (see secrets/desktop.nix); shared with study-review-quiz.
if ("/run/secrets/llm_minimax_cn_api_key" | path exists) {
  load-env { MINIMAX_CN_API_KEY: (open --raw /run/secrets/llm_minimax_cn_api_key | str trim) }
}
