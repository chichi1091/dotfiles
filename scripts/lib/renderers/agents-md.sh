#!/bin/sh
# ============================================================
# renderers/agents-md.sh - harness/rules -> AGENTS.md (連結方式)
# ============================================================
# import 非対応のツール (Codex / OpenCode) 向けに、
# harness/rules/*.md の本文を Front Matter 剥離の上で連結する。
# 更新は make harness-apply の再実行で反映される。
# ============================================================

# 既に読み込み済みなら関数定義をスキップ (二重定義の防止)
[ -n "${DOTFILES_RENDERER_AGENTS_MD_LOADED:-}" ] && return 0
DOTFILES_RENDERER_AGENTS_MD_LOADED=1

# render_agents_md <harness_dir> <source_rel> <artifact_target>
render_agents_md() {
  _ram_harness="$1"
  _ram_source="$2"
  _ram_out="$3"

  _ram_dir="${_ram_harness%/}/${_ram_source%/}"
  if [ ! -d "$_ram_dir" ]; then
    log_error "renderer(agents-md): ソースディレクトリがありません: $_ram_dir"
    return 1
  fi

  ensure_dir "$(dirname "$_ram_out")"
  _ram_tmp="${_ram_out}.tmp.$$"
  {
    gen_header md "$_ram_harness" "${_ram_source%/}/"
    printf '# Shared Rules\n\n'
    printf 'dotfiles harness から配布される共通ルール (全文連結)。\n\n'
    for _ram_f in "$_ram_dir"/*.md; do
      [ -f "$_ram_f" ] || continue
      printf -- '---\n\n<!-- from: %s -->\n\n' "$(basename "$_ram_f" .md)"
      strip_fm "$_ram_f"
      printf '\n'
    done
  } >"$_ram_tmp"
  write_atomic "$_ram_tmp" "$_ram_out"
  log_debug "renderer(agents-md): $_ram_out"
}
