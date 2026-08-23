#!/bin/sh
# ============================================================
# adapters/opencode.sh - OpenCode への配置ルール
# ============================================================
# 配置先 (AI 固有の知識はこの層に集約する):
#   グローバル指示 ~/.config/opencode/AGENTS.md (連結生成)
# 備考: エージェント/モデル束縛は opencode.json (stow) が管理する
# ============================================================

# 既に読み込み済みなら関数定義をスキップ (二重定義の防止)
[ -n "${DOTFILES_ADAPTER_OPENCODE_LOADED:-}" ] && return 0
DOTFILES_ADAPTER_OPENCODE_LOADED=1

# adapter_opencode <artifact_path> <dest_path>
adapter_opencode() {
  log_debug "adapter(opencode): $1 -> $2"
  install_target "$1" "$2"
}
