#!/bin/sh
# ============================================================
# manifest.sh - harness/manifest.yaml の簡易パーサー (共通ライブラリ)
# ============================================================
# 提供関数:
#   manifest_load <path>       manifest を読み込む (以降の関数の前提)
#   manifest_version           version の値を標準出力へ
#   manifest_list <section>    "- item" 形式のリストを1行ずつ出力
#   manifest_entries <section> ネストした key: value を1エントリ1行に連結
#
# 対応範囲 (意図的に制限):
#   - フラットな "key: value" 行
#   - トップレベル直下の "- item" リスト
#   - リスト要素内の "key: value" (2段階までのネスト)
#   複雑な構造が必要になった場合は本パーサーを拡張するか、
#   YAMLパーサー (python3 等) へ移行する。
#
# 使用例:
#   . "$(dirname "$0")/lib/manifest.sh"
#   manifest_load "$HARNESS_DIR/manifest.yaml"
#   manifest_list adapters        # => claude / codex / ...
# ============================================================

if [ -z "${DOTFILES_LOG_LOADED:-}" ]; then
  # shellcheck source=scripts/lib/log.sh
  _lib_self="${BASH_SOURCE:-$0}"
  . "${_lib_self%/*}/log.sh"
fi

# 既に読み込み済みなら関数定義をスキップ (二重定義の防止)
[ -n "${DOTFILES_MANIFEST_LOADED:-}" ] && return 0
DOTFILES_MANIFEST_LOADED=1

MANIFEST_PATH=""

# manifest_load <path>: 読み込み、以降の関数で使用するパスを設定
manifest_load() {
  MANIFEST_PATH="$1"
  if [ ! -f "$MANIFEST_PATH" ]; then
    log_error "manifest が見つかりません: $MANIFEST_PATH"
    return 1
  fi
}

# manifest_version: トップレベルの version 値を取得
manifest_version() {
  sed -n 's/^version:[[:space:]]*//p' "$MANIFEST_PATH" | head -n 1
}

# manifest_list <section>: "- item" リストを出力
manifest_list() {
  awk -v section="$1" '
    $0 ~ "^" section ":" { found = 1; next }
    found && /^[[:space:]]*#/ { next }
    found && /^[a-z_]+:/ { exit }
    found && /^[[:space:]]*-[[:space:]]/ {
      gsub(/^[[:space:]]*-[[:space:]]*/, "")
      print
    }
  ' "$MANIFEST_PATH"
}

# manifest_entries <section>: リスト要素内の key: value を
# "key: value  key: value" 形式の1行に連結して出力
manifest_entries() {
  awk -v section="$1" '
    $0 ~ "^" section ":" { found = 1; next }
    found && /^[[:space:]]*#/ { next }
    found && /^[a-z_]+:/ { exit }
    found && /^[[:space:]]*-[[:space:]]*[a-z_]+:/ {
      # エントリ開始行 ("- key: value")
      if (entry != "") print entry
      entry = $0
      gsub(/^[[:space:]]*-[[:space:]]*/, "", entry)
      next
    }
    found && /^[[:space:]]*[a-z_]+:/ {
      # エントリ継続行 ("  key: value")
      line = $0
      gsub(/^[[:space:]]*/, "", line)
      entry = entry (entry == "" ? "" : "  ") line
    }
    END { if (entry != "") print entry }
  ' "$MANIFEST_PATH"
}

# entry_get <entry_line> <key>: manifest_entries の出力行から
# 指定キーの値を標準出力へ返す (未検出時は何も出力せず 0 を返す)
#
# 実装上の注意: シェルの単語分割に依存しない (zsh はデフォルトで
# 分割を行わないため)。awk で 2+ 空白を区切りに解析する。
entry_get() {
  awk -v want="$2" '
    {
      n = split($0, pairs, /  +/)
      for (i = 1; i <= n; i++) {
        m = index(pairs[i], ": ")
        if (m > 0) {
          key = substr(pairs[i], 1, m - 1) ":"
          if (key == want) {
            print substr(pairs[i], m + 2)
            found = 1
            exit
          }
        }
      }
    }
    END { exit found ? 0 : 1 }
  ' <<EOF
$1
EOF
  # 未検出時も 0 を返す (set -e 環境での代入を安全にする)
  return 0
}
