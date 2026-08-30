#!/bin/sh
# ============================================================
# harness-export.sh - harness/ からプロジェクトへの配布
# ============================================================
# 使い方:  harness-export.sh <プロジェクトのルートパス>
# 動作:
#   1. manifest.yaml の export セクションを読み込む
#   2. 各ツール向けに rules/ をレンダリングして配置する
#      - cursor   -> .cursor/rules/*.mdc
#      - windsurf -> .windsurf/rules.md
#      - roo      -> .roo/rules/
#   3. AGENTS.md が存在しない場合のみ templates/ から雛形を配置する
# 方針:
#   - 生成物はプロジェクト側へコミットする (チーム共有のため)
#   - 既存ファイルを上書きしない (冪等性)
#
# レイアウト検出:
#   - 旧レイアウト: harness/manifest.yaml が存在
#   - 新レイアウト: harness/ が Git サブモジュール (.git ファイル)
#   - フォールバック: harness.backup/manifest.yaml
# ============================================================
set -eu

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=scripts/lib/common.sh
. "$SCRIPT_DIR/lib/common.sh"
# shellcheck source=scripts/lib/manifest.sh
. "$SCRIPT_DIR/lib/manifest.sh"
# shellcheck source=scripts/lib/renderers/_common.sh
. "$SCRIPT_DIR/lib/renderers/_common.sh"

REPO_DIR="$(dotfiles_repo_dir)"
HARNESS_DIR="$REPO_DIR/harness"

PROJECT_ROOT="${1:-}"
if [ -z "$PROJECT_ROOT" ]; then
  log_error "使用法: harness-export.sh <プロジェクトのルートパス>"
  exit 1
fi

# --- レイアウト検出と manifest パス決定 -----------------------
detect_harness_layout() {
  if [ -f "$HARNESS_DIR/manifest.yaml" ]; then
    printf 'old\n'
  elif [ -f "$HARNESS_DIR/.git" ] && grep -q 'gitdir:' "$HARNESS_DIR/.git" 2>/dev/null; then
    if [ -f "$SCRIPT_DIR/harness-manifest.yaml" ]; then
      printf 'new\n'
    elif [ -f "$REPO_DIR/harness.backup/manifest.yaml" ]; then
      printf 'backup\n'
    else
      printf 'unknown\n'
    fi
  elif [ -f "$REPO_DIR/harness.backup/manifest.yaml" ]; then
    printf 'backup\n'
  else
    printf 'unknown\n'
  fi
}

LAYOUT="$(detect_harness_layout)"
case "$LAYOUT" in
  old)
    MANIFEST_PATH="$HARNESS_DIR/manifest.yaml"
    log_info "Harness レイアウト: 旧 (harness/manifest.yaml)"
    ;;
  new)
    MANIFEST_PATH="$SCRIPT_DIR/harness-manifest.yaml"
    log_info "Harness レイアウト: 新 (サブモジュール + scripts/harness-manifest.yaml)"
    ;;
  backup)
    MANIFEST_PATH="$REPO_DIR/harness.backup/manifest.yaml"
    log_info "Harness レイアウト: バックアップ (harness.backup/manifest.yaml)"
    ;;
  *)
    log_error "Harness レイアウトを検出できません"
    exit 1
    ;;
esac

manifest_load "$MANIFEST_PATH"

log_step "Harness Export: $PROJECT_ROOT"

# --- Export エントリの処理 ---------------------------------------
# export セクションの形式:
#   - source: <harness相対パス>
#     tool: <cursor|windsurf|roo|agents-md>
#     dest: <プロジェクト相対パス>

export_count=0
export_skipped=0

while IFS= read -r entry; do
  [ -n "$entry" ] || continue

  src="$(entry_get "$entry" source:)"
  tool="$(entry_get "$entry" tool:)"
  dest="$(entry_get "$entry" dest:)"

  if [ -z "$src" ] || [ -z "$tool" ] || [ -z "$dest" ]; then
    log_error "export エントリに必須キーがありません: $entry"
    continue
  fi

  src_path="${HARNESS_DIR%/}/${src}"
  dest_path="${PROJECT_ROOT%/}/${dest}"

  # 既存ファイル/ディレクトリがある場合はスキップ (冪等性)
  if [ -e "$dest_path" ]; then
    log_info "スキップ (既存): $dest"
    export_skipped=$((export_skipped + 1))
    continue
  fi

  case "$tool" in
    cursor)
      # cursor: rules/ -> .cursor/rules/*.mdc (各 .md を .mdc としてコピー)
      if [ -d "$src_path" ]; then
        ensure_dir "$dest_path"
        for f in "$src_path"/*.md; do
          [ -f "$f" ] || continue
          base="$(basename "$f" .md)"
          cp "$f" "$dest_path/${base}.mdc"
          log_info "export: $tool $src -> $dest/${base}.mdc"
        done
        export_count=$((export_count + 1))
      else
        log_error "export(cursor): ソースディレクトリがありません: $src_path"
      fi
      ;;
    windsurf)
      # windsurf: rules/ -> .windsurf/rules.md (連結)
      if [ -d "$src_path" ]; then
        ensure_dir "$(dirname "$dest_path")"
        {
          gen_header md "$HARNESS_DIR" "$src"
          printf '# Shared Rules\n\n'
          printf 'dotfiles harness から配布される共通ルール (全文連結)。\n\n'
          for f in "$src_path"/*.md; do
            [ -f "$f" ] || continue
            printf -- '---\n\n<!-- from: %s -->\n\n' "$(basename "$f" .md)"
            strip_fm "$f"
            printf '\n'
          done
        } >"$dest_path"
        log_info "export: $tool $src -> $dest"
        export_count=$((export_count + 1))
      else
        log_error "export(windsurf): ソースディレクトリがありません: $src_path"
      fi
      ;;
    roo)
      # roo: rules/ -> .roo/rules/ (各 .md をコピー)
      if [ -d "$src_path" ]; then
        ensure_dir "$dest_path"
        for f in "$src_path"/*.md; do
          [ -f "$f" ] || continue
          cp "$f" "$dest_path/"
          log_info "export: $tool $src -> $dest/$(basename "$f")"
        done
        export_count=$((export_count + 1))
      else
        log_error "export(roo): ソースディレクトリがありません: $src_path"
      fi
      ;;
    agents-md)
      # agents-md: templates/AGENTS.md.tmpl -> AGENTS.md (雛形コピー)
      if [ -f "$src_path" ]; then
        ensure_dir "$(dirname "$dest_path")"
        cp "$src_path" "$dest_path"
        log_info "export: $tool $src -> $dest"
        export_count=$((export_count + 1))
      else
        log_error "export(agents-md): ソースファイルがありません: $src_path"
      fi
      ;;
    *)
      log_error "未知の export tool: $tool"
      ;;
  esac
done <<EOF
$(manifest_entries export)
EOF

log_info "export 完了: $export_count 件配置 / $export_skipped 件スキップ (既存ファイル)"
