#!/bin/sh
# ============================================================
# renderers/claude-command.sh - harness/workflows -> スラッシュコマンド
# ============================================================
# Claude Code のカスタムコマンド (~/.claude/commands/*.md) へ変換:
#   Front Matter:  title -> description (残りは破棄)
#   本文:          Front Matter を剥離してそのまま使用 ($ARGUMENTS 利用可)
# ============================================================

# 既に読み込み済みなら関数定義をスキップ (二重定義の防止)
[ -n "${DOTFILES_RENDERER_CLAUDE_COMMAND_LOADED:-}" ] && return 0
DOTFILES_RENDERER_CLAUDE_COMMAND_LOADED=1

# render_claude_command <harness_dir> <source_rel> <artifact_target_dir>
render_claude_command() {
  _rcc_harness="$1"
  _rcc_source="$2"
  _rcc_out_dir="$3"

  _rcc_dir="${_rcc_harness%/}/${_rcc_source%/}"
  if [ ! -d "$_rcc_dir" ]; then
    log_error "renderer(claude-command): ソースディレクトリがありません: $_rcc_dir"
    return 1
  fi

  ensure_dir "$_rcc_out_dir"
  for _rcc_f in "$_rcc_dir"/*.md; do
    [ -f "$_rcc_f" ] || continue
    _rcc_name="$(basename "$_rcc_f" .md)"
    _rcc_title="$(fm_value "$_rcc_f" title)"
    _rcc_out="$_rcc_out_dir/$_rcc_name.md"
    _rcc_tmp="${_rcc_out}.tmp.$$"
    {
      printf -- '---\n'
      printf 'description: %s\n' "${_rcc_title:-$_rcc_name}"
      printf -- '---\n\n'
      gen_header md "$_rcc_harness" "${_rcc_source%/}/$_rcc_name.md"
      printf '\n'
      strip_fm "$_rcc_f"
    } >"$_rcc_tmp"
    write_atomic "$_rcc_tmp" "$_rcc_out"
    log_debug "renderer(claude-command): $_rcc_out"
  done
}
