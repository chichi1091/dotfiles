#!/bin/sh
# ============================================================
# doctor.sh - dotfiles / Harness 環境診断
# ============================================================
# 現状 (Phase 1.7 MVP): Harness の診断のみ
# Phase 2 で追加予定:
#   - CLI 検出とバージョン表示 (brew/git/stow/gh/opencode/...)
#   - stow パッケージの symlink 状態
#   - git user.name / user.email
#   - 環境変数 (APIキー) の設定有無 (値は表示しない)
#
# 終了コード: エラー (✗) が1つでもあれば 1 を返す
# ============================================================
set -eu

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=scripts/lib/common.sh
. "$SCRIPT_DIR/lib/common.sh"
# shellcheck source=scripts/lib/manifest.sh
. "$SCRIPT_DIR/lib/manifest.sh"

HARNESS_DIR="$(dotfiles_repo_dir)/harness"

ERRORS=0
WARNINGS=0

diag_ok() {
  log_success "$1"
}

diag_warn() {
  log_warn "$1"
  WARNINGS=$((WARNINGS + 1))
}

diag_error() {
  log_error "$1"
  ERRORS=$((ERRORS + 1))
}

# --- Harness 診断 --------------------------------------------
check_harness() {
  log_step "Harness"

  # 1. Harness Version (VERSION ファイル)
  version_file=""
  if [ -f "$HARNESS_DIR/VERSION" ]; then
    version_file="$(cat "$HARNESS_DIR/VERSION")"
    diag_ok "Harness Version $version_file"
  else
    diag_error "Harness Version (VERSION ファイルが見つかりません)"
  fi

  # 2. Manifest (存在・パース可能・バージョン整合)
  manifest_v=""
  if [ -f "$HARNESS_DIR/manifest.yaml" ]; then
    if manifest_load "$HARNESS_DIR/manifest.yaml"; then
      manifest_v="$(manifest_version)"
      if [ -n "$manifest_v" ]; then
        diag_ok "Manifest (version $manifest_v)"
      else
        diag_error "Manifest (version を読み込めません)"
      fi
    else
      diag_error "Manifest (読み込みに失敗しました)"
    fi
  else
    diag_error "Manifest (manifest.yaml が見つかりません)"
  fi

  if [ -n "$version_file" ] && [ -n "$manifest_v" ] &&
    [ "$version_file" != "$manifest_v" ]; then
    diag_warn "バージョン不一致: VERSION=$version_file manifest=$manifest_v"
  fi

  # 3. Rules (harness/rules/ の .md)
  rules_count=$(find "$HARNESS_DIR/rules" -name '*.md' -type f 2>/dev/null | wc -l | tr -d ' ')
  if [ "${rules_count:-0}" -gt 0 ]; then
    diag_ok "Rules ($rules_count 件)"
  else
    diag_error "Rules (harness/rules/ に .md ファイルがありません)"
  fi

  # 4. Templates (harness/templates/ の .tmpl)
  tmpl_count=$(find "$HARNESS_DIR/templates" -name '*.tmpl' -type f 2>/dev/null | wc -l | tr -d ' ')
  if [ "$tmpl_count" -gt 0 ]; then
    diag_ok "Templates ($tmpl_count 件)"
  else
    diag_error "Templates (harness/templates/ に .tmpl ファイルがありません)"
  fi
}

check_harness

# --- 結果サマリ ----------------------------------------------
log_step "診断結果"
log_info "警告: $WARNINGS 件 / エラー: $ERRORS 件"

if [ "$ERRORS" -gt 0 ]; then
  exit 1
fi
