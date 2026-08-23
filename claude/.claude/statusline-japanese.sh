#!/bin/bash

# 日本語化されたステータスラインを表示するスクリプト
# Claude Codeのステータスライン設定から呼び出されます

input=$(cat)

# JSONから各値を抽出
model_display_name=$(echo "$input" | jq -r '.model.display_name // empty')
current_dir=$(echo "$input" | jq -r '.workspace.current_dir // empty')
output_style=$(echo "$input" | jq -r '.output_style.name // empty')
remaining=$(echo "$input" | jq -r '.context_window.remaining_percentage // empty')
used=$(echo "$input" | jq -r '.context_window.used_percentage // empty')
session_name=$(echo "$input" | jq -r '.session_name // empty')
agent_name=$(echo "$input" | jq -r '.agent.name // empty')

# 現在のトークン使用量
current_input=$(echo "$input" | jq -r '.context_window.current_usage.input_tokens // 0')
current_output=$(echo "$input" | jq -r '.context_window.current_usage.output_tokens // 0')

# トークン概算を計算
total_tokens=$((current_input + current_output))

# ステータスラインを構築
status_parts=()

# モデル名
if [ -n "$model_display_name" ]; then
    status_parts+=("モデル: $model_display_name")
fi

# エージェント名
if [ -n "$agent_name" ]; then
    status_parts+=("エージェント: $agent_name")
fi

# セッション名
if [ -n "$session_name" ]; then
    status_parts+=("セッション: $session_name")
fi

# 出力スタイル
if [ -n "$output_style" ] && [ "$output_style" != "default" ]; then
    status_parts+=("スタイル: $output_style")
fi

# トークン概算
if [ "$total_tokens" -gt 0 ]; then
    status_parts+=("トークン概算: $total_tokens")
fi

# コンテキスト使用率
if [ -n "$remaining" ] && [ "$remaining" != "null" ]; then
    status_parts+=("コンテキスト: ${remaining}%残り")
elif [ -n "$used" ] && [ "$used" != "null" ]; then
    status_parts+=("コンテキスト: ${used}%使用")
else
    # 値がまだ計算中の場合は「概算」を表示
    status_parts+=("コンテキスト: 概算")
fi

# カレントディレクトリ（短縮して表示）
if [ -n "$current_dir" ]; then
    # ホームディレクトリを~に置換
    short_dir=$(echo "$current_dir" | sed "s|^$HOME|~|")
    # 最後の2つのディレクトリのみを表示
    short_dir=$(echo "$short_dir" | sed -E 's|^.*/([^/]*/[^/]*)$|\1|')
    status_parts+=("📁 $short_dir")
fi

# ステータスラインを結合して表示（改行なし）
if [ ${#status_parts[@]} -gt 0 ]; then
    (IFS=" | "; printf "%s" "${status_parts[*]}")
fi
