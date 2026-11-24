# API keys from pass — same set as nushell/env.nu. Only loaded when the
# pass/gpg-agent setup from modules/secrets.nix is enabled.
if command -v pass >/dev/null 2>&1; then
  export DEEPSEEK_API_KEY="$(pass show api/deepseek 2>/dev/null | head -n 1)"
  export EXA_API_KEY="$(pass show api/exa 2>/dev/null | head -n 1)"
  export GITHUB_TOKEN="$(pass show api/github 2>/dev/null | head -n 1)"
fi
