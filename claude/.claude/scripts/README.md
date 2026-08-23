# Claude Code ステータスライン

GLMモデルを使用しているClaude Codeのステータスを表示するツールです。

## 機能

- 現在のモデル名
- Gitブランチ
- 変更行数
- レート制限の残量（5時間/7日間）

## インストール

スクリプトは `~/.claude/scripts/` に配置されています。

## 使い方

### 直接実行

```bash
python3 ~/.claude/scripts/statusline.py
```

### エイリアス設定（推奨）

`~/.zshrc` に以下を追加してください：

```bash
# Claude Code ステータスライン
alias statusline='python3 ~/.claude/scripts/statusline.py'
alias sl='python3 ~/.claude/scripts/statusline.py'
```

## 設定

レート制限の値は `~/.claude/statusline-config.json` で設定できます：

```json
{
  "rate_limits": {
    "5h": 1000000,
    "7d": 5000000
  }
}
```

z.aiのダッシュボード（https://z.ai/manage-apikey/rate-limits）で確認した値を設定してください。

## 環境変数

設定ファイルの代わりに環境変数でも設定できます：

```bash
export GLM_RATE_LIMIT_5H=1000000
export GLM_RATE_LIMIT_7D=5000000
```

## 出力例

```
┌─────────────────────────────────────────────────────────────┐
│ Model: glm-4.7  │  Context: 估算  │  Lines: +13/-12  │
│ Branch: feature/adjust-short-duration                       │
│ Rate 5h: 769,064/1,000,000 (76.9%)  │  Rate 7d: 3,974,203/5,000,000 (79.5%)  │
└─────────────────────────────────────────────────────────────┘
```

## トークン使用量の詳細取得

トークン使用量の詳細を確認するには：

```bash
python3 ~/.claude/scripts/token_usage.py
```
