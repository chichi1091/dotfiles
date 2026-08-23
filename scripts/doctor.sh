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

# --- Renderers / Adapters 診断 --------------------------------
check_pipeline() {
  log_step "Pipeline (Renderers / Adapters)"

  local_missing=0
  while IFS= read -r entry; do
    [ -n "$entry" ] || continue
    rend="$(entry_get "$entry" renderer:)"
    adp="$(entry_get "$entry" adapter:)"
    [ -n "$rend" ] || continue
    if [ ! -f "$SCRIPT_DIR/lib/renderers/$rend.sh" ]; then
      diag_error "renderer がありません: $rend"
      local_missing=1
    fi
    if [ ! -f "$SCRIPT_DIR/lib/adapters/$adp.sh" ]; then
      diag_error "adapter がありません: $adp"
      local_missing=1
    fi
  done <<EOF
$(manifest_entries sync)
EOF

  [ "$local_missing" -eq 0 ] && diag_ok "Renderers / Adapters (manifest の全エントリが解決済み)"
}

# --- Artifacts 診断 --------------------------------------------
check_artifacts() {
  log_step "Artifacts (.harness-staging/)"

  ARTIFACTS_DIR="$(dotfiles_repo_dir)/.harness-staging"
  if [ ! -d "$ARTIFACTS_DIR" ]; then
    diag_warn "Artifacts が未生成です (make harness を実行してください)"
    return 0
  fi

  missing=0
  total=0
  while IFS= read -r entry; do
    [ -n "$entry" ] || continue
    adp="$(entry_get "$entry" adapter:)"
    dst="$(entry_get "$entry" dest:)"
    [ -n "$dst" ] || continue
    total=$((total + 1))
    case "$dst" in
      */) artifact="$ARTIFACTS_DIR/$adp/$(basename "${dst%/}")" ;;
      *) artifact="$ARTIFACTS_DIR/$adp/$(basename "${dst#\~}")" ;;
    esac
    if [ ! -e "$artifact" ]; then
      diag_warn "artifact がありません: ${artifact#*"$(dotfiles_repo_dir)"/}"
      missing=$((missing + 1))
    fi
  done <<EOF
$(manifest_entries sync)
EOF

  if [ "$missing" -eq 0 ]; then
    diag_ok "Artifacts ($total/$total エントリ生成済み)"
  fi
}

check_harness
check_pipeline
check_artifacts

# --- 結果サマリ ----------------------------------------------
log_step "診断結果"
log_info "警告: $WARNINGS 件 / エラー: $ERRORS 件"

if [ "$ERRORS" -gt 0 ]; then
  exit 1
fi
