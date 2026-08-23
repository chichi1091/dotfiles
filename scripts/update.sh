#!/bin/sh
# ============================================================
# update.sh - dotfiles とツールチェーンの更新
# ============================================================
# 使い方: update.sh [--no-brew]
#
# 処理:
#   1. git pull (未プッシュのコミットやオフラインでも継続)
#   2. brew update / upgrade (AI CLI を含む / --no-brew でスキップ)
#   3. brew bundle (Brewfile があれば追加されたものを導入)
#   4. Harness の再生成と各AIへの反映
#   完了後: Update Complete 表示 + doctor による診断
#
# 備考: Homebrew 以外で導入した Claude Code (native install) は
#       自動更新されるため brew upgrade の対象外でも問題ない
# ============================================================
set -eu

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=scripts/lib/common.sh
. "$SCRIPT_DIR/lib/common.sh"

REPO_DIR="$(dotfiles_repo_dir)"

NO_BREW=0
[ "${1:-}" = "--no-brew" ] && NO_BREW=1

# --- 1. リポジトリ更新 ----------------------------------------
log_step "1/4 リポジトリ更新"
if git -C "$REPO_DIR" pull --ff-only; then
  log_success "リポジトリを更新しました"
else
  log_warn "git pull に失敗しました (未プッシュのコミット or オフライン)。続行します"
fi

# --- 2. Homebrew ----------------------------------------------
log_step "2/4 Homebrew"
if [ "$NO_BREW" -eq 1 ]; then
  log_info "--no-brew のためスキップしました"
elif cmd_exists brew; then
  brew update
  log_success "brew update 完了"
  brew upgrade
  log_success "brew upgrade 完了 (AI CLI を含む)"
else
  log_warn "brew が見つかりません (スキップ)"
fi

# --- 3. Brewfile ----------------------------------------------
log_step "3/4 Brewfile"
if [ "$NO_BREW" -eq 0 ] && cmd_exists brew && [ -f "$REPO_DIR/Brewfile" ]; then
  brew bundle --file "$REPO_DIR/Brewfile"
  log_success "brew bundle 完了"
else
  log_info "Brewfile の適用はスキップしました"
fi

# --- 4. Harness 再生成 ----------------------------------------
log_step "4/4 Harness 再生成"
"$SCRIPT_DIR/harness-sync.sh" --apply

# --- 完了 ------------------------------------------------------
log_banner "Update Complete"
log_info "診断を実行します"
if ! "$SCRIPT_DIR/doctor.sh"; then
  log_warn "doctor がエラーを検出しました (上の出力を確認してください)"
fi
