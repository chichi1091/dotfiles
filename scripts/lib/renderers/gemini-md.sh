#!/bin/sh
# ============================================================
# renderers/gemini-md.sh - harness/rules -> GEMINI.md (import方式)
# ============================================================
# Gemini CLI の GEMINI.md は memory import (@path) に対応している。
# harness/rules/*.md への参照行を生成する。
# ============================================================

# 既に読み込み済みなら関数定義をスキップ (二重定義の防止)
[ -n "${DOTFILES_RENDERER_GEMINI_MD_LOADED:-}" ] && return 0
DOTFILES_RENDERER_GEMINI_MD_LOADED=1

# render_gemini_md <harness_dir> <source_rel> <artifact_target>
render_gemini_md() {
  _rgm_harness="$1"
  _rgm_source="$2"
  _rgm_out="$3"

  _rgm_dir="${_rgm_harness%/}/${_rgm_source%/}"
  if [ ! -d "$_rgm_dir" ]; then
    log_error "renderer(gemini-md): ソースディレクトリがありません: $_rgm_dir"
    return 1
  fi

  ensure_dir "$(dirname "$_rgm_out")"
  _rgm_tmp="${_rgm_out}.tmp.$$"
  {
    gen_header md "$_rgm_harness" "${_rgm_source%/}/"
    printf '# Shared Rules (harness import)\n\n'
    printf 'dotfiles harness から配布される共通ルールへの参照。\n\n'
    for _rgm_f in "$_rgm_dir"/*.md; do
      [ -f "$_rgm_f" ] || continue
      printf '@import %s\n' "$_rgm_f"
    done
  } >"$_rgm_tmp"
  write_atomic "$_rgm_tmp" "$_rgm_out"
  log_debug "renderer(gemini-md): $_rgm_out"
}
