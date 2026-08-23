#!/bin/sh
# ============================================================
# renderers/claude-agent.sh - harness/agents -> サブエージェント定義
# ============================================================
# Claude Code のサブエージェント形式 (~/.claude/agents/*.md) へ変換:
#   Front Matter:  id (agents/<name>) -> name, title -> description
#   本文:          Front Matter を剥離してそのまま使用
# モデル束縛 (model:) はツール固有設定のためここでは付与しない。
# ============================================================

# 既に読み込み済みなら関数定義をスキップ (二重定義の防止)
[ -n "${DOTFILES_RENDERER_CLAUDE_AGENT_LOADED:-}" ] && return 0
DOTFILES_RENDERER_CLAUDE_AGENT_LOADED=1

# render_claude_agent <harness_dir> <source_rel> <artifact_target_dir>
render_claude_agent() {
  _rca_harness="$1"
  _rca_source="$2"
  _rca_out_dir="$3"

  _rca_dir="${_rca_harness%/}/${_rca_source%/}"
  if [ ! -d "$_rca_dir" ]; then
    log_error "renderer(claude-agent): ソースディレクトリがありません: $_rca_dir"
    return 1
  fi

  ensure_dir "$_rca_out_dir"
  for _rca_f in "$_rca_dir"/*.md; do
    [ -f "$_rca_f" ] || continue
    _rca_name="$(basename "$_rca_f" .md)"
    _rca_title="$(fm_value "$_rca_f" title)"
    _rca_out="$_rca_out_dir/$_rca_name.md"
    _rca_tmp="${_rca_out}.tmp.$$"
    {
      printf -- '---\n'
      printf 'name: %s\n' "$_rca_name"
      printf 'description: %s\n' "${_rca_title:-$_rca_name}"
      printf -- '---\n\n'
      gen_header md "$_rca_harness" "${_rca_source%/}/$_rca_name.md"
      printf '\n'
      strip_fm "$_rca_f"
    } >"$_rca_tmp"
    write_atomic "$_rca_tmp" "$_rca_out"
    log_debug "renderer(claude-agent): $_rca_out"
  done
}
