#!/bin/sh
# ============================================================
# ai.sh - AI CLI の初回ログイン手順 (共通ガイド)
# ============================================================
# bootstrap 完了時と make ai で表示する。
# 認証情報は各ツールの認証機構 (Keychain / auth.json) で管理し、
# dotfiles リポジトリには含めない。
# ============================================================

# 依存ライブラリを読み込み (未読み込みの場合のみ)
if [ -z "${DOTFILES_LOG_LOADED:-}" ]; then
  _lib_self="${BASH_SOURCE:-$0}"
  # shellcheck source=scripts/lib/log.sh
  . "${_lib_self%/*}/log.sh"
fi

# 既に読み込み済みなら関数定義をスキップ (二重定義の防止)
[ -n "${DOTFILES_AI_LOADED:-}" ] && return 0
DOTFILES_AI_LOADED=1

ai_auth_guide() {
  log_step "AI CLI 初回ログイン"
  cat <<'GUIDE'
  Claude Code : claude を起動してブラウザ認証 (認証情報は Keychain へ保存)
  Codex       : codex login (ChatGPT アカウントでサインイン)
  Gemini CLI  : gemini を起動して OAuth 認証、または ~/.env の GEMINI_API_KEY
  OpenCode    : opencode auth login
  APIキー     : ~/.env に記入 (ZAI_API_KEY / GEMINI_API_KEY / OPENAI_API_KEY / ANTHROPIC_API_KEY)
GUIDE
}
