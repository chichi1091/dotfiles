#!/bin/bash
# Claude Code ステータスライン表示スクリプト
# 3行ステータス: モデル・コンテキスト・変更行 | ブランチ | レート制限

set -euo pipefail

# 色定義
CYAN='\033[38;5;117m'
GREEN='\033[38;5;114m'
YELLOW='\033[38;5;223m'
MAGENTA='\033[38;5;205m'
BLUE='\033[38;5;75m'
GRAY='\033[38;5;245m'
RED='\033[38;5;203m'
RESET='\033[0m'
BOLD='\033[1m'

# レート制限設定（デフォルト値）
RATE_LIMIT_5H=${GLM_RATE_LIMIT_5H:-1000000}
RATE_LIMIT_7D=${GLM_RATE_LIMIT_7D:-5000000}

# トークン使用量を取得する関数
get_token_usage() {
    local period_hours=$1
    local cutoff_time

    # macOSとLinuxでdateコマンドの使い方を分ける
    if [[ "$OSTYPE" == "darwin"* ]]; then
        cutoff_time=$(date -v-${period_hours}H +%s)
    else
        cutoff_time=$(date -d "${period_hours} hours ago" +%s)
    fi

    local total_input=0
    local total_output=0

    # すべてのプロジェクトの.jsonlファイルをスキャン
    while IFS= read -r -d '' jsonl_file; do
        while IFS= read -r line; do
            # タイムスタンプを抽出
            if [[ ! "$line" =~ \"timestamp\":\s*\"([^\"]+)\" ]]; then
                continue
            fi
            timestamp="${BASH_REMATCH[1]}"

            # ISO 8601をUnix時間に変換（macOS）
            if [[ "$OSTYPE" == "darwin"* ]]; then
                # 2026-03-06T23:54:39.115Z -> Unix time
                timestamp_clean="${timestamp%.Z}"
                timestamp_clean="${timestamp_clean%.*}"
                file_ts=$(date -j -f "%Y-%m-%dT%H:%M:%S" "$timestamp_clean" +%s 2>/dev/null || echo 0)
            else
                file_ts=$(date -d "${timestamp}" +%s 2>/dev/null || echo 0)
            fi

            # 期間内のエントリのみ集計
            if [ "$file_ts" -ge "$cutoff_time" ]; then
                # GLMモデルのみを抽出
                if [[ "$line" =~ \"model\":\s*\"glm[^\"]*\" ]]; then
                    # 入力トークン
                    if [[ "$line" =~ \"input_tokens\":\s*([0-9]+) ]]; then
                        input="${BASH_REMATCH[1]}"
                        # 0でないもののみ集計
                        if [ "$input" -gt 0 ]; then
                            total_input=$((total_input + input))
                        fi
                    fi
                    # 出力トークン
                    if [[ "$line" =~ \"output_tokens\":\s*([0-9]+) ]]; then
                        output="${BASH_REMATCH[1]}"
                        if [ "$output" -gt 0 ]; then
                            total_output=$((total_output + output))
                        fi
                    fi
                fi
            fi
        done < "$jsonl_file"
    done < <(find ~/.claude/projects -name "*.jsonl" -print0 2>/dev/null)

    echo $((total_input + total_output))
}

# 現在のモデルを取得
get_current_model() {
    # 環境変数または設定から取得
    if [ -n "${ANTHROPIC_MODEL:-}" ]; then
        echo "$ANTHROPIC_MODEL"
    elif [ -n "${CLAUDE_MODEL:-}" ]; then
        echo "$CLAUDE_MODEL"
    else
        # デフォルト
        echo "glm-4.7"
    fi
}

# Git情報を取得
get_git_info() {
    if ! git rev-parse --git-dir > /dev/null 2>&1; then
        echo "N/A"
        return
    fi

    local branch
    branch=$(git branch --show-current 2>/dev/null || echo "unknown")
    echo "$branch"
}

# コンテキスト使用量を取得（簡易版）
get_context_usage() {
    # 直近のセッションファイルから推定
    local latest_session
    latest_session=$(find ~/.claude/projects -name "*.jsonl" -type f -printf '%T@ %p\n' 2>/dev/null | sort -rn | head -1 | cut -d' ' -f2-)

    if [ -z "$latest_session" ]; then
        echo "0/200K"
        return
    fi

    # セッションファイルサイズから推定（簡易）
    local size_kb
    size_kb=$(du -k "$latest_session" | cut -f1)

    # 大まかな推定（1KB ≈ 100トークンとして計算）
    local estimated_tokens=$((size_kb * 100))
    echo "${estimated_tokens}/200K"
}

# 変更行数を取得
get_changed_lines() {
    if ! git rev-parse --git-dir > /dev/null 2>&1; then
        echo "0"
        return
    fi

    # 追加・削除行数を取得
    local stats
    stats=$(git diff --shortstat 2>/dev/null || echo "")

    if [[ "$stats" =~ ([0-9]+)\ insertion[s]?\(([+-][0-9]+)\)? ]]; then
        local additions="${BASH_REMATCH[1]}"
    else
        local additions=0
    fi

    if [[ "$stats" =~ ([0-9]+)\ deletion[s]?\(([+-][0-9]+)\)? ]]; then
        local deletions="${BASH_REMATCH[1]}"
    else
        local deletions=0
    fi

    echo "+$additions/-$deletions"
}

# メイン処理
main() {
    # 各種情報を取得
    local model
    model=$(get_current_model)

    local context
    context=$(get_context_usage)

    local changed_lines
    changed_lines=$(get_changed_lines)

    local branch
    branch=$(get_git_info)

    # トークン使用量
    local tokens_5h
    local tokens_7d

    tokens_5h=$(get_token_usage 5)
    tokens_7d=$(get_token_usage 168)  # 7日 = 168時間

    # 残りトークン計算
    local remaining_5h
    local remaining_7d
    local pct_5h
    local pct_7d

    remaining_5h=$((RATE_LIMIT_5H - tokens_5h))
    remaining_7d=$((RATE_LIMIT_7D - tokens_7d))

    pct_5h=$(echo "scale=1; $remaining_5h * 100 / $RATE_LIMIT_5H" | bc 2>/dev/null || echo "N/A")
    pct_7d=$(echo "scale=1; $remaining_7d * 100 / $RATE_LIMIT_7D" | bc 2>/dev/null || echo "N/A")

    # 色の決定（残量に応じて変化）
    local rate_color_5h
    local rate_color_7d

    if (( $(echo "$pct_5h < 20" | bc -l 2>/dev/null || echo 0) )); then
        rate_color_5h="$RED"
    elif (( $(echo "$pct_5h < 50" | bc -l 2>/dev/null || echo 0) )); then
        rate_color_5h="$YELLOW"
    else
        rate_color_5h="$GREEN"
    fi

    if (( $(echo "$pct_7d < 20" | bc -l 2>/dev/null || echo 0) )); then
        rate_color_7d="$RED"
    elif (( $(echo "$pct_7d < 50" | bc -l 2>/dev/null || echo 0) )); then
        rate_color_7d="$YELLOW"
    else
        rate_color_7d="$GREEN"
    fi

    # 数字のフォーマット（3桁区切り）
    local remaining_5h_fmt
    local remaining_7d_fmt
    remaining_5h_fmt=$(echo "$remaining_5h" | sed ':a;s/\B[0-9]\{3\}\>/,&/;ta')
    remaining_7d_fmt=$(echo "$remaining_7d" | sed ':a;s/\B[0-9]\{3\}\>/,&/;ta')

    # 出力
    echo -e "${BOLD}${CYAN}┌─────────────────────────────────────────────────────────────┐${RESET}"
    echo -e "${BOLD}${CYAN}│${RESET} ${MAGENTA}Model${RESET}: ${BOLD}${model}${RESET}  │  ${BLUE}Context${RESET}: ${context}  │  ${GREEN}Lines${RESET}: ${changed_lines}  ${BOLD}${CYAN}│${RESET}"
    echo -e "${BOLD}${CYAN}│${RESET} ${YELLOW}Branch${RESET}: ${BOLD}${branch}${RESET}                                                    ${BOLD}${CYAN}│${RESET}"
    echo -e "${BOLD}${CYAN}│${RESET} ${rate_color_5h}Rate 5h${RESET}: ${remaining_5h_fmt}/${RATE_LIMIT_5H} (${pct_5h}%)  │  ${rate_color_7d}Rate 7d${RESET}: ${remaining_7d_fmt}/${RATE_LIMIT_7D} (${pct_7d}%)  ${BOLD}${CYAN}│${RESET}"
    echo -e "${BOLD}${CYAN}└─────────────────────────────────────────────────────────────┘${RESET}"
}

main "$@"
