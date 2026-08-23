#!/bin/sh
# ============================================================
# adapters/_common.sh - Adapter 共通ヘルパー
# ============================================================
# Adapter の契約:
#   adapter_<name> <artifact_path> <dest_path>
#     - 参照するのは Artifacts (.harness-staging/) 配下のみ
#     - 変換は一切行わない (配置のみ)
#     - 配置方式 (コピー) と保護規則をここで吸収する
#
# 上書き保護規則:
#   1. dest が実ファイルで内容同一      -> スキップ (冪等)
#   2. dest が生成物 (ヘッダー持ち)      -> 上書き
#   3. dest が手書きファイル             -> backup_file() で退避後に配置
#   4. dest が symlink                   -> リンク自体を削除して配置
#      (stow 管理対象と衝突しないよう、生成物は stow 対象外にする)
# ============================================================

# 既に読み込み済みなら関数定義をスキップ (二重定義の防止)
[ -n "${DOTFILES_ADAPTERS_COMMON_LOADED:-}" ] && return 0
DOTFILES_ADAPTERS_COMMON_LOADED=1

# install_generated <artifact_file> <dest_file>: 1ファイルを配置
install_generated() {
  _ig_artifact="$1"
  _ig_dest="$2"

  if [ ! -f "$_ig_artifact" ]; then
    log_error "adapter: artifact が見つかりません: $_ig_artifact"
    return 1
  fi

  # 1. 実ファイルで内容同一ならスキップ
  if [ -f "$_ig_dest" ] && [ ! -L "$_ig_dest" ] && cmp -s "$_ig_artifact" "$_ig_dest"; then
    log_info "変更なし: $_ig_dest"
    return 0
  fi

  ensure_dir "$(dirname "$_ig_dest")"

  # 既存ファイルの保護
  if [ -L "$_ig_dest" ]; then
    # 4. symlink はリンクのみ削除 (リンク先は無傷)
    log_warn "symlink を生成物で置き換えます: $_ig_dest"
    rm -f "$_ig_dest"
  elif [ -f "$_ig_dest" ]; then
    if head -n 5 "$_ig_dest" | grep -q "$GENERATED_MARKER"; then
      # 2. 過去の生成物は上書き
      log_info "生成物を更新: $_ig_dest"
    else
      # 3. 手書きファイルは退避後に配置
      backup_file "$_ig_dest"
    fi
  fi

  # アトミック配置
  _ig_tmp="${_ig_dest}.harness.tmp.$$"
  cp "$_ig_artifact" "$_ig_tmp" && mv -f "$_ig_tmp" "$_ig_dest"
  log_success "配置: $_ig_dest"
}

# install_generated_dir <artifact_dir> <dest_dir>: ディレクトリ配下を配置
install_generated_dir() {
  _igd_artifact_dir="$1"
  _igd_dest_dir="${2%/}"

  if [ ! -d "$_igd_artifact_dir" ]; then
    log_error "adapter: artifact ディレクトリが見つかりません: $_igd_artifact_dir"
    return 1
  fi

  for _igd_f in "$_igd_artifact_dir"/*; do
    [ -f "$_igd_f" ] || continue
    install_generated "$_igd_f" "$_igd_dest_dir/$(basename "$_igd_f")" || return 1
  done
}

# install_target <artifact_path> <dest_path>: ファイル/ディレクトリを自動判別
install_target() {
  if [ -d "$1" ]; then
    install_generated_dir "$1" "$2"
  else
    install_generated "$1" "$2"
  fi
}
