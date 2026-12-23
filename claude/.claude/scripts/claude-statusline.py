#!/usr/bin/env python3
"""
Claude Code の使用状況を表示するステータスライン。

Claude Code はこのスクリプトを起動し、statusLine 情報の JSON を stdin に流し込みます。
表示はすべてその JSON だけから組み立てます（ネットワーク・キャッシュは使わない）。

  - rate_limits.five_hour / seven_day : サブスクリプションの 5時間枠・7日枠（Pro/Max/Ultra のみ、
                                         セッション最初の API 応答の後から入る）
  - context_window.used_percentage    : コンテキスト使用率（自動 compact 上限に対する割合）

参考: https://code.claude.com/docs/en/statusline
"""

import sys
import json
import time
from pathlib import Path

# ANSI 256色（ターミナルのテーマに馴染む落ち着いた色合い）
C = {
    "reset":   "\033[0m",
    "green":   "\033[38;5;114m",
    "yellow":  "\033[38;5;223m",
    "red":     "\033[38;5;203m",
    "gray":    "\033[38;5;245m",
    "magenta": "\033[38;5;205m",
}


# ============================== 表示フォーマット ==============================
def format_reset_time(resets_at_sec):
    """リセット時刻（Unix epoch 秒）を「残り時間」に整形する。

    ★お好みで書き換えてください★ 例: 「3時間12分」「あと3:12」、1時間切りで赤くする など。
    """
    diff_sec = resets_at_sec - time.time()
    if diff_sec <= 0:
        return "まもなく"
    days = int(diff_sec // 86400)
    hours = int((diff_sec % 86400) // 3600)
    minutes = int((diff_sec % 3600) // 60)
    if days:
        return f"{days}d{hours}h"
    return f"{hours}h{minutes}m"


def color_for_pct(pct):
    """使用率に応じて色を返す（緑→黄→赤）。"""
    if pct >= 80:
        return C["red"]
    if pct >= 50:
        return C["yellow"]
    return C["green"]


# ブロック文字: 1/8 刻みの部分ブロックで滑らかな棒グラフを描く
_BAR_PARTS = ["", "▏", "▎", "▍", "▌", "▋", "▊", "▉"]
_BAR_FULL = "█"
_BAR_EMPTY = "░"


def render_bar(pct, width=8):
    """使用率(%) を幅 width マスの棒グラフで描く。例: 33% / width=8 → '██▋░░░░░'"""
    pct = max(0, min(100, pct))
    total_eighths = round(pct / 100 * width * 8)
    full = total_eighths // 8
    rem = total_eighths % 8
    bar = _BAR_FULL * full
    if rem:
        bar += _BAR_PARTS[rem]
    bar += _BAR_EMPTY * (width - full - (1 if rem else 0))
    return bar


def _num(value):
    """数値なら float で、そうでなければ None を返す（bool は除外）。"""
    if isinstance(value, (int, float)) and not isinstance(value, bool):
        return float(value)
    return None


# ============================== 各パーツ ==============================
def render_rate_limit(label, window, show_bar=True):
    """rate_limits の1枠（five_hour / seven_day）を描く。値が無ければ灰色の 'label -'。"""
    window = window if isinstance(window, dict) else {}
    pct = _num(window.get("used_percentage"))
    if pct is None:
        return f"{C['gray']}{label} -{C['reset']}"
    text = f"{label} {render_bar(pct)} {pct:.0f}%" if show_bar else f"{label} {pct:.0f}%"
    out = f"{color_for_pct(pct)}{text}{C['reset']}"
    resets_at = _num(window.get("resets_at"))
    if resets_at is not None:
        out += f" {C['gray']}⏳{format_reset_time(resets_at)}{C['reset']}"
    return out


def context_pct(ctx):
    """context_window から使用率(%) を得る。used_percentage が無ければトークン数から計算。"""
    if not isinstance(ctx, dict):
        return None
    pct = _num(ctx.get("used_percentage"))
    if pct is not None:
        return pct
    used = _num(ctx.get("total_input_tokens"))
    size = _num(ctx.get("context_window_size"))
    if used is not None and size:
        return min(100.0, used * 100 / size)
    return None


# ============================== メイン ==============================
def main():
    try:
        payload = json.load(sys.stdin)
    except (json.JSONDecodeError, ValueError):
        payload = {}
    if not isinstance(payload, dict):
        payload = {}

    parts = []

    # --- モデル名 ---
    model = (payload.get("model") or {}).get("display_name")
    if model:
        parts.append(f"{C['magenta']}{model}{C['reset']}")

    # --- サブスクリプションの利用枠（5時間 / 7日） ---
    limits = payload.get("rate_limits")
    limits = limits if isinstance(limits, dict) else {}
    parts.append(render_rate_limit("5h", limits.get("five_hour")))
    parts.append(render_rate_limit("7d", limits.get("seven_day"), show_bar=False))

    # --- コンテキスト使用率 ---
    pct = context_pct(payload.get("context_window"))
    if pct is not None:
        parts.append(f"{color_for_pct(pct)}Ctx {render_bar(pct)} {pct:.0f}%{C['reset']}")
    else:
        parts.append(f"{C['gray']}Ctx -{C['reset']}")

    # --- カレントディレクトリ ---
    cwd = payload.get("cwd") or (payload.get("workspace") or {}).get("current_dir")
    if cwd:
        short = str(cwd).replace(str(Path.home()), "~")
        parts.append(f"{C['gray']}📁 {short}{C['reset']}")

    sys.stdout.write(" | ".join(parts))


if __name__ == "__main__":
    main()
