# dotfiles

macOS 開発環境の構成管理リポジトリ。
zsh + Homebrew + GNU Stow によるシンボリックリンク管理で、AI コーディング環境 (OpenCode / Claude Code / Codex / Gemini CLI) を含む環境を `git clone` → `make bootstrap` の2ステップで再現する。

## 設計方針

| 方針 | 内容 |
| ---- | ---- |
| 公式推奨構成 | 各ツールの公式ドキュメントが定める設定ファイル配置・インストール方法に従う |
| 冪等性 | `bootstrap.sh` は何度実行しても安全。既存ファイルは `~/dotfiles-backup/YYYY-MM-DD_HHMMSS/` へ退避 |
| セキュリティ | 設定のみを Git 管理し、認証情報 (APIキー・OAuthトークン) は絶対にコミットしない |
| 保守性 | ツールごとに stow パッケージを分離し、追加・削除が容易な構成 |

## ディレクトリ構成

```text
├── Brewfile            # CLI ツール (brew bundle)
├── Brewfile.gui        # GUI アプリ (cask)
├── Makefile            # make bootstrap / doctor / link / ...
├── .env.example        # APIキー テンプレート (値は空)
├── scripts/
│   ├── bootstrap.sh    # セットアップ (冪等)
│   ├── doctor.sh       # 環境診断
│   ├── backup.sh       # 手動バックアップ
│   └── update.sh       # 更新
├── zsh/                # ~/.zshrc, ~/.zprofile
├── git/                # ~/.gitconfig
├── ssh/                # ~/.ssh/config (秘密鍵は管理外)
├── config/             # ~/.config/{karabiner,gh}
├── claude/             # ~/.claude/ (settings, statusline, scripts)
├── codex/              # ~/.codex/ (config.toml, AGENTS.md)
├── gemini/             # ~/.gemini/ (settings.json, GEMINI.md)
└── opencode/           # ~/.config/opencode/ (opencode.json, plugins)
```text

各ディレクトリは GNU Stow のパッケージ。`make link` で `~` 配下へシンボリックリンクが張られる。

## セットアップ

```bash
git clone <repository-url> ~/projects/dotfiles
cd ~/projects/dotfiles
make bootstrap
```

詳細な手順・各ツールの初回ログイン方法は「AI開発環境」セクションを参照。

## セキュリティ

- APIキーは `~/.env` (Git管理外) に記述し、`~/.zshrc` が読み込む
- OAuth 認証 (Claude Code / Codex / Gemini CLI) は各ツールの login コマンドで再取得する (Keychain 保存)
- `.gitignore` により `*.env`, `auth.json`, `oauth*.json`, `hosts.yml` 等を二重防御

---

以降のセクション (AI開発環境 / トラブルシュート / Mac移行 / FAQ) は実装の完了に合わせて追記される。
