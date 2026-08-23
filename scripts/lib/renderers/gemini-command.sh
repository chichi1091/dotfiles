#!/bin/sh
# ============================================================
# renderers/gemini-command.sh - harness/workflows -> TOMLコマンド
# ============================================================
# Gemini CLI のカスタムコマンド (~/.gemini/commands/*.toml) へ変換。
# 形式 (公式ドキュメント docs/cli/custom-commands.md 準拠):
#   description = "<title>"          (任意)
#   prompt = """<本文>"""            (必須, {{args}} 利用可)
#
# 制限: 本文に \"\"\" (三重引用符) を含むワークフローは変換できない
# ============================================================

# 既に読み込み済みなら関数定義をスキップ (二重定義の防止)
[ -n "${DOTFILES_RENDERER_GEMINI_COMMAND_LOADED:-}" ] && return 0
DOTFILES_RENDERER_GEMINI_COMMAND_LOADED=1

# render_gemini_command <harness_dir> <source_rel> <artifact_target_dir>
render_gemini_command() {
  _rgc_harness="$1"
  _rgc_source="$2"
  _rgc_out_dir="$3"

  _rgc_dir="${_rgc_harness%/}/${_rgc_source%/}"
  if [ ! -d "$_rgc_dir" ]; then
    log_error "renderer(gemini-command): ソースディレクトリがありません: $_rgc_dir"
    return 1
  fi

  ensure_dir "$_rgc_out_dir"
  for _rgc_f in "$_rgc_dir"/*.md; do
    [ -f "$_rgc_f" ] || continue
    _rgc_name="$(basename "$_rgc_f" .md)"
    _rgc_title="$(fm_value "$_rgc_f" title)"
    if strip_fm "$_rgc_f" | grep -q '"""'; then
      log_error "renderer(gemini-command): $_rgc_name に三重引用符が含まれ変換できません"
      return 1
    fi
    _rgc_out="$_rgc_out_dir/$_rgc_name.toml"
    _rgc_tmp="${_rgc_out}.tmp.$$"
    {
      gen_header toml "$_rgc_harness" "${_rgc_source%/}/$_rgc_name.md"
      printf 'description = "%s"\n' "${_rgc_title:-$_rgc_name}"
      printf 'prompt = """\n'
      strip_fm "$_rgc_f"
      printf '"""\n'
    } >"$_rgc_tmp"
    write_atomic "$_rgc_tmp" "$_rgc_out"
    log_debug "renderer(gemini-command): $_rgc_out"
  done
}
