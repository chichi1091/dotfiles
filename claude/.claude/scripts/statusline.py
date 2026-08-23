#!/usr/bin/env python3
"""
Claude Code ステータスライン表示スクリプト
Python版：正確なトークン集計と簡潔な出力
"""

import json
import os
import re
import subprocess
from datetime import datetime, timedelta, timezone
from pathlib import Path

# 色定義（ANSIエスケープシーケンス）
CYAN = '\033[38;5;117m'
GREEN = '\033[38;5;114m'
YELLOW = '\033[38;5;223m'
MAGENTA = '\033[38;5;205m'
BLUE = '\033[38;5;75m'
GRAY = '\033[38;5;245m'
RED = '\033[38;5;203m'
RESET = '\033[0m'
BOLD = '\033[1m'

def load_config():
    """設定ファイルを読み込む"""
    config_path = Path.home() / ".claude" / "statusline-config.json"
    default_config = {
        "rate_limits": {"5h": 1000000, "7d": 5000000},
        "display": {"show_context": True, "show_lines": True, "show_branch": True}
    }

    if config_path.exists():
        try:
            with open(config_path, 'r') as f:
                config = json.load(f)
                # 環境変数で上書き可能
                if os.getenv('GLM_RATE_LIMIT_5H'):
                    config["rate_limits"]["5h"] = int(os.getenv('GLM_RATE_LIMIT_5H'))
                if os.getenv('GLM_RATE_LIMIT_7D'):
                    config["rate_limits"]["7d"] = int(os.getenv('GLM_RATE_LIMIT_7D'))
                return config
        except (json.JSONDecodeError, IOError):
            pass

    # 環境変数をチェック
    if os.getenv('GLM_RATE_LIMIT_5H'):
        default_config["rate_limits"]["5h"] = int(os.getenv('GLM_RATE_LIMIT_5H'))
    if os.getenv('GLM_RATE_LIMIT_7D'):
        default_config["rate_limits"]["7d"] = int(os.getenv('GLM_RATE_LIMIT_7D'))

    return default_config

# 設定を読み込み
CONFIG = load_config()
RATE_LIMIT_5H = CONFIG["rate_limits"]["5h"]
RATE_LIMIT_7D = CONFIG["rate_limits"]["7d"]

def parse_timestamp(timestamp_str: str) -> datetime | None:
    """ISO 8601形式のタイムスタンプをパース"""
    try:
        # ミリ秒を含む形式: 2026-03-06T23:54:39.115Z
        if '.' in timestamp_str:
            timestamp_str = timestamp_str.replace('Z', '+00:00')
            return datetime.fromisoformat(timestamp_str)
        else:
            timestamp_str = timestamp_str.replace('Z', '+00:00')
            return datetime.fromisoformat(timestamp_str)
    except (ValueError, AttributeError):
        return None

def get_token_usage(period_hours: int) -> int:
    """指定された期間のトークン使用量を集計"""
    claude_dir = Path.home() / ".claude"
    projects_dir = claude_dir / "projects"
    cutoff_time = datetime.now(timezone.utc) - timedelta(hours=period_hours)

    total_tokens = 0

    for jsonl_file in projects_dir.glob("**/*.jsonl"):
        try:
            with open(jsonl_file, 'r') as f:
                for line in f:
                    try:
                        entry = json.loads(line)

                        # タイムスタンプ確認
                        timestamp_str = entry.get("timestamp")
                        if not timestamp_str:
                            continue

                        timestamp = parse_timestamp(timestamp_str)
                        if not timestamp or timestamp < cutoff_time:
                            continue

                        # GLMモデルのみ
                        message = entry.get("message", {})
                        model = message.get("model", "")
                        if not model.startswith("glm"):
                            continue

                        # トークン集計
                        usage = message.get("usage", {})
                        input_tokens = usage.get("input_tokens", 0)
                        output_tokens = usage.get("output_tokens", 0)

                        if input_tokens > 0 or output_tokens > 0:
                            total_tokens += input_tokens + output_tokens

                    except (json.JSONDecodeError, KeyError):
                        continue

        except (IOError, OSError):
            continue

    return total_tokens

def get_git_info() -> dict:
    """Git情報を取得"""
    info = {
        "branch": "N/A",
        "changed_lines": "+0/-0"
    }

    try:
        # ブランチ名
        result = subprocess.run(
            ["git", "branch", "--show-current"],
            capture_output=True, text=True, timeout=5
        )
        if result.returncode == 0:
            info["branch"] = result.stdout.strip()

        # 変更行数
        result = subprocess.run(
            ["git", "diff", "--shortstat"],
            capture_output=True, text=True, timeout=5
        )
        if result.returncode == 0:
            stats = result.stdout.strip()
            additions = 0
            deletions = 0

            match = re.search(r'(\d+) insertion', stats)
            if match:
                additions = int(match.group(1))

            match = re.search(r'(\d+) deletion', stats)
            if match:
                deletions = int(match.group(1))

            info["changed_lines"] = f"+{additions}/-{deletions}"

    except (subprocess.TimeoutExpired, FileNotFoundError):
        pass

    return info

def format_number(num: int) -> str:
    """数字を3桁区切りでフォーマット"""
    return f"{num:,}"

def get_rate_color(remaining_pct: float) -> str:
    """残量に応じた色を返す"""
    if remaining_pct < 20:
        return RED
    elif remaining_pct < 50:
        return YELLOW
    else:
        return GREEN

def main():
    # 情報を収集
    model = os.getenv('ANTHROPIC_MODEL', os.getenv('CLAUDE_MODEL', 'glm-4.7'))
    git_info = get_git_info()

    # トークン使用量
    tokens_5h = get_token_usage(5)
    tokens_7d = get_token_usage(168)  # 7日 = 168時間

    # 残りトークン
    remaining_5h = RATE_LIMIT_5H - tokens_5h
    remaining_7d = RATE_LIMIT_7D - tokens_7d
    pct_5h = (remaining_5h / RATE_LIMIT_5H) * 100
    pct_7d = (remaining_7d / RATE_LIMIT_7D) * 100

    # 色の決定
    rate_color_5h = get_rate_color(pct_5h)
    rate_color_7d = get_rate_color(pct_7d)

    # ボックス描画
    top = f"{BOLD}{CYAN}┌─────────────────────────────────────────────────────────────┐{RESET}"
    bottom = f"{BOLD}{CYAN}└─────────────────────────────────────────────────────────────┘{RESET}"

    line1 = f"{BOLD}{CYAN}│{RESET} {MAGENTA}Model{RESET}: {BOLD}{model}{RESET}  │  {BLUE}Context{RESET}: 估算  │  {GREEN}Lines{RESET}: {git_info['changed_lines']}  {BOLD}{CYAN}│{RESET}"
    line2 = f"{BOLD}{CYAN}│{RESET} {YELLOW}Branch{RESET}: {BOLD}{git_info['branch']}{RESET}{RESET}{' ' * (52 - len(git_info['branch']))}{BOLD}{CYAN}│{RESET}"
    line3 = f"{BOLD}{CYAN}│{RESET} {rate_color_5h}Rate 5h{RESET}: {format_number(remaining_5h)}/{format_number(RATE_LIMIT_5H)} ({pct_5h:.1f}%)  │  {rate_color_7d}Rate 7d{RESET}: {format_number(remaining_7d)}/{format_number(RATE_LIMIT_7D)} ({pct_7d:.1f}%)  {BOLD}{CYAN}│{RESET}"

    print(top)
    print(line1)
    print(line2)
    print(line3)
    print(bottom)

if __name__ == "__main__":
    main()
