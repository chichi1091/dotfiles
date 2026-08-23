#!/bin/sh
# ============================================================
# ai.sh - AI CLI のインストールフォールバックとログインガイド
# ============================================================
# - ai_install_fallbacks: brew bundle で導入できなかった AI CLI を
#   公式インストール方法で導入する (bootstrap から利用 / 冪等)
# - ai_auth_guide: 初回ログイン手順の表示 (bootstrap と make ai で共用)
#
# 認証情報は各ツールの認証機構 (Keychain / auth.json) で管理し、
# dotfiles リポジトリには含めない。
# ============================================================

# 依存ライブラリを読み込み (未読み込みの場合のみ)
if [ -z "${DOTFILES_LOG_LOADED:-}" ]; then
  _lib_self="${BASH_SOURCE:-$0}"
  # shellcheck source=scripts/lib/log.sh
  . "${_lib_self%/*}/log.sh"
fi
if [ -z "${DOTFILES_COMMON_LOADED:-}" ]; then
  _lib_self="${BASH_SOURCE:-$0}"
  # shellcheck source=scripts/lib/common.sh
  . "${_lib_self%/*}/common.sh"
fi

# 既に読み込み済みなら関数定義をスキップ (二重定義の防止)
[ -n "${DOTFILES_AI_LOADED:-}" ] && return 0
DOTFILES_AI_LOADED=1

# ai_install_fallbacks: 存在しない AI CLI を公式方法で導入する
# いずれかが失敗しても継続し、結果をサマリ表示する
ai_install_fallbacks() {
  _aif_installed=0
  _aif_failed=0

  # Claude Code: 公式 native install (自動更新付き)
  # https://code.claude.com/docs/en/setup
  if ! cmd_exists claude; then
    log_info "Claude Code を公式インストーラで導入します"
    if curl -fsSL https://claude.ai/install.sh | bash; then
      _aif_installed=$((_aif_installed + 1))
    else
      log_warn "Claude Code の導入に失敗しました"
      _aif_failed=$((_aif_failed + 1))
    fi
  fi

  # Codex: 公式インストーラ
  # https://github.com/openai/codex
  if ! cmd_exists codex; then
    log_info "Codex を公式インストーラで導入します"
    if curl -fsSL https://chatgpt.com/codex/install.sh | sh; then
      _aif_installed=$((_aif_installed + 1))
    else
      log_warn "Codex の導入に失敗しました"
      _aif_failed=$((_aif_failed + 1))
    fi
  fi

  # OpenCode: 公式インストーラ
  # https://opencode.ai/docs
  if ! cmd_exists opencode; then
    log_info "OpenCode を公式インストーラで導入します"
    if curl -fsSL https://opencode.ai/install | bash; then
      _aif_installed=$((_aif_installed + 1))
    else
      log_warn "OpenCode の導入に失敗しました"
      _aif_failed=$((_aif_failed + 1))
    fi
  fi

  # Gemini CLI: 公式 npm パッケージ (npm が利用可能な場合のみ)
  # https://github.com/google-gemini/gemini-cli
  if ! cmd_exists gemini && cmd_exists npm; then
    log_info "Gemini CLI を npm で導入します"
    if npm install -g @google/gemini-cli; then
      _aif_installed=$((_aif_installed + 1))
    else
      log_warn "Gemini CLI の導入に失敗しました"
      _aif_failed=$((_aif_failed + 1))
    fi
  fi

  if [ "$_aif_installed" -gt 0 ]; then
    log_success "フォールバック導入: $_aif_installed 件"
  fi
  if [ "$_aif_failed" -gt 0 ]; then
    log_warn "フォールバック失敗: $_aif_failed 件 (brew での導入を確認してください)"
  fi
  [ "$_aif_failed" -eq 0 ]
}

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
