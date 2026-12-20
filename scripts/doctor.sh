#!/bin/sh
# ============================================================
# doctor.sh - dotfiles / Harness 環境診断
# ============================================================
# 使い方:
#   doctor.sh                 全項目を診断する
#   doctor.sh --harness-only  Harness と配管のみ診断する (CI 向け)
#
# 診断項目:
#   [Harness]   VERSION / manifest / rules / templates
#   [Pipeline]  manifest の renderer / adapter が解決できるか
#   [Artifacts] .harness-staging/ の生成状況
#   [CLI]       git brew stow gh opencode claude codex gemini (+ バージョン)
#   [Stow]      stow パッケージの symlink 状態
#   [Env]       APIキー環境変数の設定有無 (値は表示しない)
#   [Git]       user.name / user.email
#
# 終了コード: エラー (✗) が1つでもあれば 1
# ============================================================
set -eu

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=scripts/lib/common.sh
. "$SCRIPT_DIR/lib/common.sh"
# shellcheck source=scripts/lib/manifest.sh
. "$SCRIPT_DIR/lib/manifest.sh"
# shellcheck source=scripts/lib/stow.sh
. "$SCRIPT_DIR/lib/stow.sh"

REPO_DIR="$(dotfiles_repo_dir)"
HARNESS_DIR="$REPO_DIR/harness"

HARNESS_ONLY=0
case "${1:-}" in
  "") ;;
  --harness-only) HARNESS_ONLY=1 ;;
  *)
    printf '不明なオプション: %s (使えるのは --harness-only のみ)\n' "$1" >&2
    exit 2
    ;;
esac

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

  ARTIFACTS_DIR="$REPO_DIR/.harness-staging"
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
      diag_warn "artifact がありません: ${artifact#*"$REPO_DIR"/}"
      missing=$((missing + 1))
    fi
  done <<EOF
$(manifest_entries sync)
EOF

  if [ "$missing" -eq 0 ]; then
    diag_ok "Artifacts ($total/$total エントリ生成済み)"
  fi
}

# --- CLI ツール診断 --------------------------------------------
check_cli() {
  log_step "CLI Tools"
  for tool in git brew stow gh opencode claude codex gemini; do
    if cmd_exists "$tool"; then
      # バージョン番号のみ抽出 (ツールによって書式が異なるため)
      v="$("$tool" --version 2>&1 | grep -Eo '[0-9]+([.][0-9]+)+' | head -n 1)"
      if [ -n "$v" ]; then
        diag_ok "$tool $v"
      else
        diag_ok "$tool (バージョン不明)"
      fi
    else
      diag_error "$tool (not found)"
    fi
  done
}

# --- Stow symlink 診断 -----------------------------------------
check_stow() {
  log_step "Stow Symlinks"
  # shellcheck disable=SC2154
  for pkg in $STOW_PACKAGES; do
    pkg_dir="$REPO_DIR/$pkg"
    if [ ! -d "$pkg_dir" ]; then
      diag_warn "$pkg (パッケージディレクトリがありません)"
      continue
    fi
    linked=0
    empty=1
    while IFS= read -r f; do
      [ -n "$f" ] || continue
      empty=0
      rel="${f#"$pkg_dir"/}"
      target="$HOME/$rel"
      if [ -L "$target" ]; then
        # readlink -f: macOS 12.3+ / GNU coreutils で利用可能
        resolved="$(readlink -f "$target" 2>/dev/null || printf '%s' "$target")"
        if [ "$resolved" = "$f" ]; then
          linked=$((linked + 1))
        else
          diag_warn "$target -> $resolved (リンク先が想定と異なります)"
        fi
      elif [ -e "$target" ]; then
        diag_error "$target (実ファイルがリンクを妨げています)"
      else
        diag_error "$target (リンクされていません)"
      fi
    done <<EOF
$(find "$pkg_dir" -type f ! -name '.DS_Store' | sort)
EOF
    if [ "$empty" -eq 1 ]; then
      # 空パッケージは未実装であり異常ではない
      log_info "$pkg: 管理ファイルなし"
    elif [ "$linked" -gt 0 ]; then
      diag_ok "$pkg ($linked files linked)"
    fi
  done
}

# --- 環境変数診断 (APIキー) ------------------------------------
check_env() {
  log_step "Environment Variables (APIキー)"
  # 値は表示しない (設定有無のみ)
  for var in OPENAI_API_KEY ANTHROPIC_API_KEY GEMINI_API_KEY ZAI_API_KEY; do
    if printenv "$var" >/dev/null 2>&1 ||
      { [ -f "$HOME/.env" ] && grep -Eq "^${var}=.+" "$HOME/.env"; }; then
      diag_ok "$var 設定済み"
    else
      diag_warn "$var 未設定 (~/.env に記入してください)"
    fi
  done
}

# --- Git 設定診断 ----------------------------------------------
check_git() {
  log_step "Git Config"
  name="$(git config --global user.name 2>/dev/null || true)"
  email="$(git config --global user.email 2>/dev/null || true)"
  if [ -n "$name" ]; then
    diag_ok "user.name = $name"
  else
    diag_warn "user.name 未設定"
  fi
  if [ -n "$email" ]; then
    diag_ok "user.email = $email"
  else
    diag_warn "user.email 未設定"
  fi
}

# --- 実行 ------------------------------------------------------
# Harness は廃止 (後継: quantum-harness)。check_harness / check_pipeline /
# check_artifacts は参照用に残すが実行しない。--harness-only は互換のため受け付ける。
if [ "$HARNESS_ONLY" -eq 0 ]; then
  check_cli
  check_stow
  check_env
  check_git
fi

log_step "診断結果"
log_info "警告: $WARNINGS 件 / エラー: $ERRORS 件"

if [ "$ERRORS" -gt 0 ]; then
  exit 1
fi
