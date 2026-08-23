#!/bin/bash
# Claude Codeのトークン使用量を追跡するスクリプト

CLAUDE_DIR="$HOME/.claude"
PROJECTS_DIR="$CLAUDE_DIR/projects"

# 集計期間（秒）
HOURS_5=$((5 * 60 * 60))
DAYS_7=$((7 * 24 * 60 * 60))

# 現在時刻（Unix時間）
NOW=$(date +%s)

# トークン使用量を集計する関数
aggregate_tokens() {
    local period_seconds=$1
    local period_name=$2

    local total_input=0
    local total_output=0
    local total_requests=0
    local cutoff_time=$((NOW - period_seconds))

    # すべてのプロジェクトの.jsonlファイルをスキャン
    while IFS= read -r -d '' jsonl_file; do
        # cutoff_time以降のエントリを処理
        while IFS= read -r line; do
            # タイムスタンプを抽出して比較
            timestamp=$(echo "$line" | jq -r '.timestamp // empty' 2>/dev/null)
            if [ -z "$timestamp" ]; then
                continue
            fi

            # ISO 8601形式をUnix時間に変換
            timestamp_unix=$(date -j -f "%Y-%m-%dT%H:%M:%S" "$timestamp" +%s 2>/dev/null)
            if [ -z "$timestamp_unix" ]; then
                # ミリ秒を含む形式を試す
                timestamp_unix=$(date -j -f "%Y-%m-%dT%H:%M:%S.%NZ" "${timestamp}Z" +%s 2>/dev/null)
            fi

            if [ -z "$timestamp_unix" ]; then
                continue
            fi

            # 期間内のエントリのみ集計
            if [ "$timestamp_unix" -ge "$cutoff_time" ]; then
                # modelがglmで始まるもののみ（GLMモデルのAPI呼び出し）
                model=$(echo "$line" | jq -r '.message.model // empty' 2>/dev/null)
                if [[ "$model" == glm* ]]; then
                    input=$(echo "$line" | jq -r '.message.usage.input_tokens // 0' 2>/dev/null)
                    output=$(echo "$line" | jq -r '.message.usage.output_tokens // 0' 2>/dev/null)

                    # 有効なトークン数のみ集計（0でないもの）
                    if [ "$input" -gt 0 ] || [ "$output" -gt 0 ]; then
                        total_input=$((total_input + input))
                        total_output=$((total_output + output))
                        total_requests=$((total_requests + 1))
                    fi
                fi
            fi
        done < "$jsonl_file"
    done < <(find "$PROJECTS_DIR" -name "*.jsonl" -print0)

    local total_tokens=$((total_input + total_output))
    echo "$period_name: $total_tokens トークン (入力: $total_input, 出力: $total_output, リクエスト: $total_requests)"
}

# 結果を表示
echo "=== GLMトークン使用量 ==="
aggregate_tokens $HOURS_5 "過去5時間"
aggregate_tokens $DAYS_7 "過去7日間"
