#!/bin/sh
# ============================================================
# adapters/claude.sh - Claude Code への配置ルール
# ============================================================
# 配置先 (AI 固有の知識はこの層に集約する):
#   グローバル指示   ~/.claude/CLAUDE.md
#   サブエージェント ~/.claude/agents/*.md
#   スラッシュコマンド ~/.claude/commands/*.md
# ============================================================

# 既に読み込み済みなら関数定義をスキップ (二重定義の防止)
[ -n "${DOTFILES_ADAPTER_CLAUDE_LOADED:-}" ] && return 0
DOTFILES_ADAPTER_CLAUDE_LOADED=1

# adapter_claude <artifact_path> <dest_path>
adapter_claude() {
  log_debug "adapter(claude): $1 -> $2"
  install_target "$1" "$2"
}
