#!/usr/bin/env python3
"""
Claude Codeのトークン使用量を追跡するスクリプト
GLM APIのレート制限を監視するために使用
"""

import json
import os
from datetime import datetime, timedelta
from pathlib import Path
from collections import defaultdict

# z.aiのレート制限（ユーザー設定可能）
RATE_LIMITS = {
    "5h": 1000000,   # 5時間: 100万トークン
    "7d": 5000000,   # 7日間: 500万トークン
}

def parse_timestamp(timestamp_str: str) -> datetime | None:
    """ISO 8601形式のタイムスタンプをパース"""
    try:
        # ミリ秒を含む形式: 2026-03-06T23:54:39.115Z
        if '.' in timestamp_str:
            timestamp_str = timestamp_str.replace('Z', '+00:00')
            return datetime.fromisoformat(timestamp_str)
        else:
            # ミリ秒を含まない形式
            timestamp_str = timestamp_str.replace('Z', '+00:00')
            return datetime.fromisoformat(timestamp_str)
    except (ValueError, AttributeError):
        return None

def aggregate_tokens(period_hours: int, period_name: str) -> dict:
    """指定された期間のトークン使用量を集計"""
    claude_dir = Path.home() / ".claude"
    projects_dir = claude_dir / "projects"

    # UTCで比較するために、現在時刻をaware datetimeにする
    from datetime import timezone
    cutoff_time = datetime.now(timezone.utc) - timedelta(hours=period_hours)

    stats = {
        "input_tokens": 0,
        "output_tokens": 0,
        "total_tokens": 0,
        "requests": 0,
        "by_model": defaultdict(lambda: {"input": 0, "output": 0, "total": 0, "requests": 0}),
        "by_project": defaultdict(lambda: {"input": 0, "output": 0, "total": 0, "requests": 0}),
    }

    # すべてのプロジェクトの.jsonlファイルをスキャン
    for jsonl_file in projects_dir.glob("**/*.jsonl"):
        project_name = jsonl_file.parent.name

        try:
            with open(jsonl_file, 'r') as f:
                for line in f:
                    try:
                        entry = json.loads(line)

                        # タイムスタンプを確認
                        timestamp_str = entry.get("timestamp")
                        if not timestamp_str:
                            continue

                        timestamp = parse_timestamp(timestamp_str)
                        if not timestamp:
                            continue

                        # 期間内のエントリのみ処理
                        if timestamp < cutoff_time:
                            continue

                        # メッセージ情報を取得
                        message = entry.get("message", {})
                        model = message.get("model", "")

                        # GLMモデルのみを集計
                        if not model.startswith("glm"):
                            continue

                        usage = message.get("usage", {})
                        input_tokens = usage.get("input_tokens", 0)
                        output_tokens = usage.get("output_tokens", 0)

                        # 有効なトークン数のみ集計
                        if input_tokens == 0 and output_tokens == 0:
                            continue

                        total = input_tokens + output_tokens
                        stats["input_tokens"] += input_tokens
                        stats["output_tokens"] += output_tokens
                        stats["total_tokens"] += total
                        stats["requests"] += 1

                        # モデル別集計
                        stats["by_model"][model]["input"] += input_tokens
                        stats["by_model"][model]["output"] += output_tokens
                        stats["by_model"][model]["total"] += total
                        stats["by_model"][model]["requests"] += 1

                        # プロジェクト別集計
                        stats["by_project"][project_name]["input"] += input_tokens
                        stats["by_project"][project_name]["output"] += output_tokens
                        stats["by_project"][project_name]["total"] += total
                        stats["by_project"][project_name]["requests"] += 1

                    except (json.JSONDecodeError, KeyError):
                        continue

        except (IOError, OSError):
            continue

    return stats

def format_number(num: int) -> str:
    """数字を3桁区切りでフォーマット"""
    return f"{num:,}"

def calculate_remaining(used: int, limit: int) -> dict:
    """残りトークン数を計算"""
    remaining = limit - used
    percentage = (remaining / limit) * 100 if limit > 0 else 0
    return {
        "remaining": remaining,
        "percentage": percentage,
        "used": used,
        "limit": limit,
    }

def main():
    print("╔════════════════════════════════════════════════════════╗")
    print("║         GLM トークン使用量とレート制限状況              ║")
    print("╚════════════════════════════════════════════════════════╝")
    print()

    # 5時間集計
    stats_5h = aggregate_tokens(5, "5時間")
    limit_5h = RATE_LIMITS["5h"]
    remaining_5h = calculate_remaining(stats_5h["total_tokens"], limit_5h)

    print("【過去5時間】")
    print(f"  使用: {format_number(stats_5h['total_tokens'])} トークン")
    print(f"    入力: {format_number(stats_5h['input_tokens'])} | 出力: {format_number(stats_5h['output_tokens'])}")
    print(f"  残り: {format_number(remaining_5h['remaining'])} / {format_number(limit_5h)} ({remaining_5h['percentage']:.1f}%)")
    print(f"  リクエスト: {stats_5h['requests']} 件")
    print()

    # 7日間集計
    stats_7d = aggregate_tokens(168, "7日間")  # 7日 = 168時間
    limit_7d = RATE_LIMITS["7d"]
    remaining_7d = calculate_remaining(stats_7d["total_tokens"], limit_7d)

    print("【過去7日間】")
    print(f"  使用: {format_number(stats_7d['total_tokens'])} トークン")
    print(f"    入力: {format_number(stats_7d['input_tokens'])} | 出力: {format_number(stats_7d['output_tokens'])}")
    print(f"  残り: {format_number(remaining_7d['remaining'])} / {format_number(limit_7d)} ({remaining_7d['percentage']:.1f}%)")
    print(f"  リクエスト: {stats_7d['requests']} 件")
    print()

    # モデル別集計
    if stats_7d["by_model"]:
        print("【モデル別 (7日間)】")
        for model, data in sorted(stats_7d["by_model"].items(), key=lambda x: x[1]["total"], reverse=True):
            print(f"  {model}: {format_number(data['total'])} トークン (入: {format_number(data['input'])}, 出: {format_number(data['output'])}, {data['requests']} 件)")
        print()

if __name__ == "__main__":
    main()
