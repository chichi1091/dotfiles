#!/usr/bin/env python3
"""
z.ai (GLM) の使用状況を表示する Claude Code ステータスライン。

データソース（ハイブリッド）:
  - z.ai monitor API  : 5hトークン枠・MCP/検索ツール枠・リセット時刻（5分キャッシュ付き）
  - ローカル計算      : 現在の会話のコンテキスト窓使用率（transcript_path から）

Claude Code はこのスクリプトを起動し、statusLine 情報の JSON を stdin に流し込みます。
"""

import sys
import os
import json
import time
import urllib.request
import urllib.error
from pathlib import Path

# ============================== 設定 ==============================
CACHE_DIR = Path.home() / ".claude" / "cache"
CACHE_FILE = CACHE_DIR / "zai-quota.json"
CACHE_TTL = 300            # 秒（5分）。statusLine は頻繁に実行されるため API 負荷を抑える
ZAI_API_URL = "https://api.z.ai/api/monitor/usage/quota/limit"
API_TIMEOUT = 5            # 秒。長くするとステータスラインの描画がブロックされる
CONTEXT_WINDOW_LIMIT = 200_000   # GLM のコンテキスト窓上限（トークン）。モデル依存の推定値。

# ANSI 256色（ターミナルのテーマに馴染む落ち着いた色合い）
C = {
    "reset":   "\033[0m",
    "cyan":    "\033[38;5;117m",
    "green":   "\033[38;5;114m",
    "yellow":  "\033[38;5;223m",
    "red":     "\033[38;5;203m",
    "gray":    "\033[38;5;245m",
    "blue":    "\033[38;5;75m",
    "magenta": "\033[38;5;205m",
}


# ====================== z.ai monitor API（キャッシュ付き） ======================
def fetch_quota():
    """z.ai monitor API からクォータ情報を取得する。

    戻り値は API の data オブジェクト（dict）。取得失敗時は古いキャッシュに
    フォールバックし、それも無ければ None を返す（呼び出し元は表示を省略する）。
    """
    CACHE_DIR.mkdir(parents=True, exist_ok=True)

    cached_data = _read_cache()
    if cached_data is not None:
        return cached_data   # TTL 内のキャッシュがあればそれを使う（API を叩かない）

    api_key = os.environ.get("ZAI_API_KEY") or os.environ.get("Z_AI_API_KEY")
    if not api_key:
        return _stale_cache_or_none()   # キー無し → 古いキャッシュへ

    req = urllib.request.Request(
        ZAI_API_URL,
        headers={
            "Authorization": f"Bearer {api_key}",
            "accept": "application/json",
        },
    )
    try:
        with urllib.request.urlopen(req, timeout=API_TIMEOUT) as resp:
            payload = json.loads(resp.read().decode("utf-8"))
    except (urllib.error.URLError, urllib.error.HTTPError,
            json.JSONDecodeError, OSError, ValueError):
        return _stale_cache_or_none()   # ネットワーク/パース失敗 → 古いキャッシュへ

    data = payload.get("data") if isinstance(payload, dict) else None
    if isinstance(data, dict):
        CACHE_FILE.write_text(json.dumps({"fetched_at": time.time(), "data": data}))
    return data


def _read_cache():
    """TTL 内のキャッシュがあれば data を返し、無ければ None。"""
    if not CACHE_FILE.exists():
        return None
    try:
        cached = json.loads(CACHE_FILE.read_text())
        if time.time() - cached.get("fetched_at", 0) < CACHE_TTL:
            data = cached.get("data")
            return data if isinstance(data, dict) else None
    except (json.JSONDecodeError, OSError):
        pass
    return None


def _stale_cache_or_none():
    """期限切れでもキャッシュがあればそれを返す（フォールバック）。"""
    if not CACHE_FILE.exists():
        return None
    try:
        cached = json.loads(CACHE_FILE.read_text())
        data = cached.get("data")
        return data if isinstance(data, dict) else None
    except (json.JSONDecodeError, OSError):
        return None


# ====================== コンテキスト窓使用率（ローカル計算） ======================
def get_context_usage(transcript_path):
    """transcript の末尾の最新 usage から、現在のコンテキスト窓使用率(%) を計算する。

    次回リクエストで送信されるトークン量 = input + cache_read + cache_creation。
    これをコンテキスト窓上限で割って使用率(%)にする。
    """
    if not transcript_path:
        return None
    path = Path(transcript_path)
    if not path.exists():
        return None

    last_usage = None
    try:
        with open(path, "r", encoding="utf-8") as f:
            for line in f:
                line = line.strip()
                if not line:
                    continue
                try:
                    entry = json.loads(line)
                except json.JSONDecodeError:
                    continue
                msg = entry.get("message")
                if isinstance(msg, dict):
                    usage = msg.get("usage")
                    if isinstance(usage, dict):
                        last_usage = usage
    except OSError:
        return None

    if not last_usage:
        return None
    used = (
        last_usage.get("input_tokens", 0)
        + last_usage.get("cache_read_input_tokens", 0)
        + last_usage.get("cache_creation_input_tokens", 0)
    )
    if used <= 0 or CONTEXT_WINDOW_LIMIT <= 0:
        return None
    return min(100, round(used / CONTEXT_WINDOW_LIMIT * 100))


# ============================== 表示フォーマット ==============================
def format_reset_time(next_reset_ms):
    """リセット時刻（epoch ミリ秒）を人が読める「残り時間」に整形する。

    ★ユーザー実装推奨エリア★
    ここは表示の好み（UX）が反映される部分です。デフォルトは「3h12m」形式ですが、
    お好みで書き換えてください。例:
      - 「3時間12分」     （日本語表記）
      - 「あと3:12」      （コロン表記）
      - 「残 3h」         （時間単位のみ）
      - しきい値で色を変える（1時間切りなら赤、など）

    引数:
        next_reset_ms : リセット時刻の Unix epoch（ミリ秒）
    現在時刻は time.time()（秒）で取れます。
    """
    now_ms = time.time() * 1000
    diff_sec = (next_reset_ms - now_ms) / 1000.0
    if diff_sec <= 0:
        return "リセット予定"          # nextResetTime が過去なら安全側に倒す
    hours = int(diff_sec // 3600)
    minutes = int((diff_sec % 3600) // 60)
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
    """使用率(%) を幅 width マスの棒グラフで描く。

    例: 33% / width=8 → '██▋░░░░░'
    """
    pct = max(0, min(100, pct))
    total_eighths = round(pct / 100 * width * 8)   # 全体を 1/8 単位に換算
    full = total_eighths // 8                       # 完全に塗りつぶすマス数
    rem = total_eighths % 8                         # 端数（部分ブロック1個で表す）
    bar = _BAR_FULL * full
    if rem:
        bar += _BAR_PARTS[rem]
    bar += _BAR_EMPTY * (width - full - (1 if rem else 0))
    return bar


# ============================== メイン ==============================
def main():
    try:
        payload = json.load(sys.stdin)
    except json.JSONDecodeError:
        payload = {}
    if not isinstance(payload, dict):
        payload = {}

    parts = []

    # --- モデル名 ---
    model = (payload.get("model") or {}).get("display_name")
    if model:
        parts.append(f"{C['magenta']}{model}{C['reset']}")

    # --- z.ai API: 5hトークン枠 / MCPツール枠 / リセット時間 ---
    quota = fetch_quota()
    if isinstance(quota, dict) and isinstance(quota.get("limits"), list):
        for limit in quota["limits"]:
            if not isinstance(limit, dict):
                continue
            ltype = limit.get("type")

            if ltype == "TOKENS_LIMIT":
                pct = limit.get("percentage")
                if isinstance(pct, (int, float)):
                    parts.append(f"{color_for_pct(pct)}5h {render_bar(pct)} {pct}%{C['reset']}")
                nxt = limit.get("nextResetTime")
                if isinstance(nxt, (int, float)):
                    parts.append(f"{C['gray']}⏳{format_reset_time(nxt)}{C['reset']}")

            elif ltype == "TIME_LIMIT":
                remaining = limit.get("remaining")
                if isinstance(remaining, (int, float)):
                    parts.append(f"{C['blue']}MCP残{int(remaining)}{C['reset']}")

    # --- コンテキスト窓使用率（transcript から計算） ---
    transcript = payload.get("transcript_path")
    ctx_pct = get_context_usage(transcript)
    if ctx_pct is not None:
        parts.append(f"{color_for_pct(ctx_pct)}Ctx {render_bar(ctx_pct)} {ctx_pct}%{C['reset']}")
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
