#!/bin/sh
# ============================================================
# harness-sync.sh - Harness 配布パイプラインの指揮 (Orchestrator)
# ============================================================
# パイプライン:
#   Harness (harness/)          ツール非依存の資産
#     ↓ Renderer (lib/renderers/)   形式変換のみ
#   Artifacts (.harness-staging/)   生成物の一時置き場
#     ↓ Adapter (lib/adapters/)     配置のみ
#   Target AI (~/.claude/ 等)
#
# 使い方:
#   harness-sync.sh           Artifacts まで生成 (dry-run 相当、$HOME 不改変)
#   harness-sync.sh --apply   Artifacts 生成 + AI へ反映
#
# このスクリプトは manifest の解釈と各層の呼び出しのみを行う
# (ロジックは lib/ の各層に局所化する)
# ============================================================
set -eu

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=scripts/lib/common.sh
. "$SCRIPT_DIR/lib/common.sh"
# shellcheck source=scripts/lib/manifest.sh
. "$SCRIPT_DIR/lib/manifest.sh"
# shellcheck source=scripts/lib/renderers/_common.sh
. "$SCRIPT_DIR/lib/renderers/_common.sh"
# shellcheck source=scripts/lib/adapters/_common.sh
. "$SCRIPT_DIR/lib/adapters/_common.sh"

REPO_DIR="$(dotfiles_repo_dir)"
HARNESS_DIR="$REPO_DIR/harness"
ARTIFACTS_DIR="$REPO_DIR/.harness-staging"

APPLY=0
DIFF=0
case "${1:-}" in
  --apply) APPLY=1 ;;
  --diff) DIFF=1 ;;
esac

# --- manifest 読込とバージョン整合 ---------------------------
manifest_load "$HARNESS_DIR/manifest.yaml"

log_step "Harness Information"

version_file=""
[ -f "$HARNESS_DIR/VERSION" ] && version_file="$(cat "$HARNESS_DIR/VERSION")"
manifest_v="$(manifest_version)"

if [ -n "$version_file" ]; then
  log_success "VERSION: $version_file"
else
  log_warn "VERSION ファイルがありません"
fi
if [ -n "$manifest_v" ]; then
  log_success "Manifest version: $manifest_v"
else
  log_error "manifest.yaml から version を読み込めませんでした"
  exit 1
fi
if [ -n "$version_file" ] && [ "$version_file" != "$manifest_v" ]; then
  log_warn "バージョン不一致: VERSION=$version_file manifest=$manifest_v"
fi

mode="render (Artifacts のみ)"
[ "$APPLY" -eq 1 ] && mode="apply (AI へ反映)"
log_info "モード: $mode"

# --- Phase 1: Render (Harness -> Artifacts) -------------------
log_step "Render: Harness -> Artifacts"

# manifest に無い古い生成物が残らないよう、Artifacts を毎回再構築する
rm -rf "$ARTIFACTS_DIR"
ensure_dir "$ARTIFACTS_DIR"

render_failures=0
render_count=0
# ヒアドキュメントでループを現在のシェルで実行 (カウンタを保持)
while IFS= read -r entry; do
  [ -n "$entry" ] || continue

  src="$(entry_get "$entry" source:)"
  rend="$(entry_get "$entry" renderer:)"
  adp="$(entry_get "$entry" adapter:)"

  if [ -z "$src" ] || [ -z "$rend" ] || [ -z "$adp" ]; then
    log_error "sync エントリに必須キーがありません: $entry"
    render_failures=$((render_failures + 1))
    continue
  fi

  renderer_file="$SCRIPT_DIR/lib/renderers/$rend.sh"
  if [ ! -f "$renderer_file" ]; then
    log_error "renderer が見つかりません: $rend ($renderer_file)"
    render_failures=$((render_failures + 1))
    continue
  fi
  # shellcheck source=scripts/lib/renderers/_common.sh
  . "$renderer_file"

  # renderer 関数名: ハイフン -> アンダースコア
  render_fn="render_${rend%-*}_${rend#*-}"
  # dest 末尾が / なら複数ファイル (basename のディレクトリ)、それ以外は単一ファイル
  dst="$(entry_get "$entry" dest:)"
  case "$dst" in
    */) artifact_target="$ARTIFACTS_DIR/$adp/$(basename "${dst%/}")" ;;
    *) artifact_target="$ARTIFACTS_DIR/$adp/$(basename "${dst#\~}")" ;;
  esac

  if "$render_fn" "$HARNESS_DIR" "$src" "$artifact_target"; then
    log_info "render: $rend -> ${artifact_target#"$REPO_DIR"/}"
    render_count=$((render_count + 1))
  else
    log_error "render 失敗: $rend ($src)"
    render_failures=$((render_failures + 1))
  fi
done <<EOF
$(manifest_entries sync)
EOF

log_info "render 完了: $render_count 件 / 失敗: $render_failures 件"
[ "$render_failures" -eq 0 ] || exit 1

# --- Phase 2: Apply (Artifacts -> Target AI) -------------------
if [ "$APPLY" -eq 1 ]; then
  log_step "Apply: Artifacts -> Target AI"

  apply_failures=0
  while IFS= read -r entry; do
    [ -n "$entry" ] || continue

    adp="$(entry_get "$entry" adapter:)"
    dst="$(entry_get "$entry" dest:)"
    if [ -z "$adp" ] || [ -z "$dst" ]; then continue; fi

    adapter_file="$SCRIPT_DIR/lib/adapters/$adp.sh"
    if [ ! -f "$adapter_file" ]; then
      log_error "adapter が見つかりません: $adp ($adapter_file)"
      apply_failures=$((apply_failures + 1))
      continue
    fi
    # shellcheck source=scripts/lib/adapters/_common.sh
    . "$adapter_file"

    # dest の ~ を $HOME へ展開
    case "$dst" in
      "~"*) dst="$HOME${dst#\~}" ;;
    esac
    case "$dst" in
      */) artifact_path="$ARTIFACTS_DIR/$adp/$(basename "${dst%/}")" ;;
      *) artifact_path="$ARTIFACTS_DIR/$adp/$(basename "$dst")" ;;
    esac

    adapter_fn="adapter_$adp"
    if ! "$adapter_fn" "$artifact_path" "$dst"; then
      log_error "apply 失敗: $adp ($dst)"
      apply_failures=$((apply_failures + 1))
    fi
  done <<EOF
$(manifest_entries sync)
EOF

  [ "$apply_failures" -eq 0 ] || exit 1
elif [ "$DIFF" -eq 1 ]; then
  # --- Phase 2: Diff (Artifacts vs 配置先) ---------------------
  # apply 前に変更予定を確認するためのモード
  log_step "Diff: Artifacts vs 配置先"

  changes=0
  while IFS= read -r entry; do
    [ -n "$entry" ] || continue

    adp="$(entry_get "$entry" adapter:)"
    dst="$(entry_get "$entry" dest:)"
    [ -n "$dst" ] || continue
    case "$dst" in
      "~"*) dst="$HOME${dst#\~}" ;;
    esac
    case "$dst" in
      */)
        artifact_dir="$ARTIFACTS_DIR/$adp/$(basename "${dst%/}")"
        for f in "$artifact_dir"/*; do
          [ -f "$f" ] || continue
          target="$dst/$(basename "$f")"
          if [ ! -f "$target" ]; then
            log_info "新規配置: $target"
            changes=$((changes + 1))
          elif ! cmp -s "$f" "$target"; then
            log_info "変更あり: $target"
            diff -u "$target" "$f" || true
            changes=$((changes + 1))
          fi
        done
        ;;
      *)
        artifact="$ARTIFACTS_DIR/$adp/$(basename "$dst")"
        if [ ! -f "$artifact" ]; then
          log_error "artifact がありません: $artifact"
          changes=$((changes + 1))
        elif [ ! -f "$dst" ]; then
          log_info "新規配置: $dst"
          changes=$((changes + 1))
        elif ! cmp -s "$artifact" "$dst"; then
          log_info "変更あり: $dst"
          diff -u "$dst" "$artifact" || true
          changes=$((changes + 1))
        fi
        ;;
    esac
  done <<EOF
$(manifest_entries sync)
EOF

  if [ "$changes" -eq 0 ]; then
    log_success "No changes"
  else
    log_info "変更: $changes 件 (反映するには make harness-apply)"
  fi
else
  log_step "Artifacts (.harness-staging/)"
  find "$ARTIFACTS_DIR" -type f | sort |
    while IFS= read -r f; do echo "  ${f#"$REPO_DIR"/}"; done
  log_info "AI へ反映するには: make harness-apply"
fi
