#!/bin/sh
# ============================================================
# adapters/codex.sh - Codex への配置ルール
# ============================================================
# 配置先 (AI 固有の知識はこの層に集約する):
#   グローバル指示 ~/.codex/AGENTS.md (連結生成・import非対応)
# 備考: ~/.codex/config.toml は stow (codexパッケージ) が管理する
# ============================================================

# 既に読み込み済みなら関数定義をスキップ (二重定義の防止)
[ -n "${DOTFILES_ADAPTER_CODEX_LOADED:-}" ] && return 0
DOTFILES_ADAPTER_CODEX_LOADED=1

# adapter_codex <artifact_path> <dest_path>
adapter_codex() {
  log_debug "adapter(codex): $1 -> $2"
  install_target "$1" "$2"
}
