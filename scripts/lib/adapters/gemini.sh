#!/bin/sh
# ============================================================
# adapters/gemini.sh - Gemini CLI への配置ルール
# ============================================================
# 配置先 (AI 固有の知識はこの層に集約する):
#   グローバル指示 ~/.gemini/GEMINI.md
#   TOMLコマンド   ~/.gemini/commands/*.toml
# ============================================================

# 既に読み込み済みなら関数定義をスキップ (二重定義の防止)
[ -n "${DOTFILES_ADAPTER_GEMINI_LOADED:-}" ] && return 0
DOTFILES_ADAPTER_GEMINI_LOADED=1

# adapter_gemini <artifact_path> <dest_path>
adapter_gemini() {
  log_debug "adapter(gemini): $1 -> $2"
  install_target "$1" "$2"
}
