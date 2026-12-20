# dotfiles — AI開発環境を再現するハーネス付きdotfiles

zsh + Homebrew + GNU Stow + Harness Engineering により、
`git clone` と `make bootstrap` の2ステップで AI コーディング環境
(OpenCode / Claude Code / Codex / Gemini CLI) を含む macOS 開発環境を再現する。

```text
git clone <repo> ~/projects/dotfiles
cd ~/projects/dotfiles
make bootstrap      # これだけでセットアップ完了 + 診断まで自動実行
```

> [!NOTE]
> **Harness は廃止しました。** bootstrap / update からの自動配布 (`harness-sync --apply`) と
> `make harness*` ターゲットは削除済みです。後継は別リポジトリ **quantum-harness**
> (Claude Code の `~/.claude/` に Markdown を置くだけで動く自律開発システム QUANTUM) です。
> 以下の Harness に関する記述は参照用に残しています。

| 項目 | 状態 |
| ---- | ---- |
| Harness パイプライン | Harness → Renderer → Artifacts → Adapter → Target AI |
| 品質ゲート | `make validate` = check (4種の静的検査) + test |
| E2E 検証 | クリーン clone → bootstrap → doctor の全工程で検証済み |
| 冪等性 | bootstrap / link / harness-apply は何度実行しても安全 |
| セキュリティ | APIキー・OAuthトークンは Git 管理外 (`~/.env` / Keychain) |

## 目次

1. [Overview](#1-overview)
2. [Features](#2-features)
3. [Architecture](#3-architecture)
4. [Directory Structure](#4-directory-structure)
5. [Quick Start](#5-quick-start)
6. [AI Tools](#6-ai-tools)
7. [QUANTUM (旧 Harness Engineering)](#7-quantum-旧-harness-engineering)
8. [Make Commands](#8-make-commands)
9. [Daily Workflow](#9-daily-workflow)
10. [Mac Migration](#10-mac-migration)
11. [Troubleshooting](#11-troubleshooting)
12. [FAQ](#12-faq)
13. [Design Principles](#13-design-principles)
14. [Roadmap](#14-roadmap)
15. [Verified Environment](#15-verified-environment)

## 1. Overview

### 解決したい課題

AI コーディングツールを複数使う開発環境には、次の問題がある。

- ツールごとに設定ファイルの場所・形式が異なり、新しい Mac での再構築が煩雑
- 「コーディング規約」などの共通ルールをツールごとに重複して保守することになる
- API キーなどの秘密情報をうっかりリポジトリへコミットするリスク

### このリポジトリの答え

- **設定の一元管理**: OS・開発環境・AI ツールの設定を GNU Stow で `$HOME` へリンク
- **Harness Engineering**: ツール非依存の共通資産 (ルール・エージェント・ワークフロー) を
   単一のソース (harness/) で管理し、各 AI へ自動配布
- **Security by Default**: 秘密情報は `~/.env` (Git 管理外) と OS の Keychain に集約

### AI開発環境の再現性

`make bootstrap` だけで次まで完了する。

1. Homebrew 導入 (未導入なら公式スクリプト)
2. Brewfile 適用 (CLI ツール・AI CLI)
3. AI CLI フォールバック (brew で入らなければ公式インストーラ)
4. Oh My Zsh 導入
5. 既存ファイルの退避 (`~/dotfiles-backup/YYYY-MM-DD_HHMMSS/`) + stow リンク
6. `~/.env` 生成 (APIキーテンプレート、値は空)
7. Harness 生成と各 AI へ反映
8. 診断 (doctor) の自動実行

## 2. Features

| 機能 | 説明 |
| ---- | ---- |
| One-command bootstrap | `git clone` → `make bootstrap` の2ステップで環境再現 |
| Harness Engineering | 共通ルール・エージェント・ワークフローを単一ソースで管理し、4 AI へ自動配布 |
| Renderer / Adapter Architecture | 形式変換と配置を独立させ、新 AI 追加時に既存資産を変更しない |
| AI Tool Management | OpenCode / Claude Code / Codex / Gemini CLI の導入・設定・更新を一元化 |
| Stow Management | ツール単位の stow パッケージ分割、競合時は自動バックアップ退避 |
| E2E Verified | クリーン clone からの全工程を実際に検証 (ローカル E2E) |
| Idempotent Bootstrap | どのコマンドも何度実行しても同じ状態に収束 |
| Quality Gates | `make validate` で静的検査・テスト・生成・診断を一括ゲート (CI 利用可) |

## 3. Architecture

### Harness 配布パイプライン

```text
┌──────────────────────────────────────────────────┐
│ Harness (harness/)                               │
│ ツール非依存の共通資産 (Single Source of Truth)   │
│ rules / agents / prompts / workflows / ...       │
└────────────────────┬─────────────────────────────┘
                     │ 形式変換のみ (AI の配置パスを知らない)
                     ▼
┌──────────────────────────────────────────────────┐
│ Renderer (scripts/lib/renderers/)                │
│ claude-md / gemini-md / agents-md / ...          │
└────────────────────┬─────────────────────────────┘
                     │ 生成物の一時置き場 (検証ポイント)
                     ▼
┌──────────────────────────────────────────────────┐
│ Artifacts (.harness-staging/)                    │
│ make harness でここまで生成 / make harness-diff  │
│ で変更予定を事前確認できる                        │
└────────────────────┬─────────────────────────────┘
                     │ 配置のみ (変換しない / 上書き保護つき)
                     ▼
┌──────────────────────────────────────────────────┐
│ Adapter (scripts/lib/adapters/)                  │
│ claude / codex / gemini / opencode               │
└────────────────────┬─────────────────────────────┘
                     ▼
        Target AI (~/.claude/CLAUDE.md など)
```

### 4レイヤーの責務

| レイヤー | 場所 | 責務 |
| ---- | ---- | ---- |
| dotfiles | `zsh/` `git/` `ssh/` `config/` 他 stow パッケージ | ツール固有の静的設定を `$HOME` へリンク |
| scripts | `scripts/*.sh` + `scripts/lib/` | 運用コマンド (bootstrap / doctor / ...) と共通ライブラリ |
| config | 各 stow パッケージ内の設定ファイル | モデル束縛・権限・キーバインドなど AI 固有値 |
| harness | `harness/` + manifest.yaml | ツール非依存の共通資産と配布定義 |

## 4. Directory Structure

```text
dotfiles/
├── Brewfile                 # CLI パッケージ (手書き管理 / カテゴリ別)
├── Brewfile.gui             # GUI アプリ (make gui で任意適用)
├── Makefile                 # 全 make コマンドの入口
├── .env.example             # APIキーテンプレート (値は空)
├── .markdownlint-cli2.yaml  # make check 用の Markdown 検査設定
├── .yamllint.yaml           # make check 用の YAML 検査設定
├── .shellcheckrc            # shellcheck プロジェクト設定
│
├── harness/                 # 共通資産 (Single Source of Truth)
│   ├── manifest.yaml        #   配布定義 (sync / export)
│   ├── VERSION              #   SemVer
│   ├── rules/               #   コーディング規約などの横断ルール
│   ├── agents/              #   エージェント定義 (中立形式)
│   ├── prompts/             #   再利用プロンプト
│   ├── workflows/           #   ワークフロー定義
│   ├── contexts/            #   コンテキストテンプレート
│   └── templates/           #   プロジェクト配布用雛形
│
├── scripts/
│   ├── bootstrap.sh         # セットアップ (冪等 / 完了時に doctor 自動実行)
│   ├── doctor.sh            # 環境診断 (--harness-only で CI 向け)
│   ├── backup.sh            # バックアップ / 復元 (restore)
│   ├── update.sh            # 更新 (git pull + brew upgrade + harness 再生成)
│   ├── link.sh / unlink.sh  # stow 単体操作
│   ├── harness-sync.sh      # Harness 配布パイプラインの指揮
│   ├── harness-export.sh    # プロジェクトへの配布 (未実装)
│   ├── lib/                 # 共通ライブラリ (colors/log/common/manifest/stow/ai)
│   │   ├── renderers/       #   形式変換層 (6 renderer)
│   │   └── adapters/        #   配置層 (4 adapter + 共通)
│   └── ...
│
├── tests/                   # ユニットテスト (make test)
│   ├── golden_test.sh       #   Renderer Golden Test
│   ├── parser_test.sh       #   Manifest Parser Test
│   ├── pipeline_test.sh     #   Harness Pipeline Test
│   ├── fixtures/            #   固定入力 (本物の資産に依存しない)
│   └── golden/              #   期待値スナップショット
│
├── zsh/                     # → ~/.zshrc, ~/.zprofile
├── git/                     # → ~/.gitconfig
├── ssh/                     # → ~/.ssh/config (秘密鍵は管理外)
├── config/                  # → ~/.config/{karabiner,gh}
├── claude/                  # → ~/.claude/ (settings, statusline, scripts)
├── codex/                   # → ~/.codex/ (config.toml)
├── gemini/                  # → ~/.gemini/ (settings.json)
└── opencode/                # → ~/.config/opencode/ (opencode.json, plugins)
```

## 5. Quick Start

```bash
git clone <repository-url> ~/projects/dotfiles
cd ~/projects/dotfiles
make bootstrap
make doctor    # bootstrap 完了時に自動実行されるが、単体でも確認できる
```

bootstrap 完了後の 手動作業は2つだけ。

1. API キーを `~/.env` に記入 (`cp` は bootstrap が済ませている)
2. 各 AI CLI へログイン (`make ai` で手順を表示)

## 6. AI Tools

| ツール | インストール | ログイン | APIキー | 管理対象 (stow) | 管理対象外 |
| ---- | ---- | ---- | ---- | ---- | ---- |
| OpenCode | `brew install anomalyco/tap/opencode` (公式tap) | `opencode auth login` | `~/.env` (ZAI等) | opencode.json, tui.json, plugins/ | AGENTS.md (生成物), auth.json, DB |
| Claude Code | `brew install --cask claude-code` | `claude` 起動 → ブラウザ認証 (Keychain保存) | 不要 (OAuth) / `ANTHROPIC_API_KEY` | settings.json, statusline*, scripts/ | CLAUDE.md (生成物), ~/.claude.json, 履歴 |
| Codex | `brew install --cask codex` | `codex login` (ChatGPT) | 不要 (OAuth) / `OPENAI_API_KEY` | config.toml (model設定のみ) | AGENTS.md (生成物), auth.json, trusted paths |
| Gemini CLI | `brew install gemini-cli` | `gemini` 起動 → OAuth / `GEMINI_API_KEY` | `~/.env` | settings.json | GEMINI.md (生成物), oauth_creds.json |

共通仕様:

- いずれの CLI も brew で導入できなければ bootstrap が公式インストーラでフォールバックする
- Claude Code のグローバル指示 (`~/.claude/CLAUDE.md` ほか) は別リポジトリ **quantum-harness** の `install.sh` が配置する (dotfiles からは配布しない)
- API キーはすべて `~/.env` に集約し、`~/.zshrc` が読み込む (値のリポジトリコミットは禁止)

## 7. QUANTUM (旧 Harness Engineering)

Harness Engineering は廃止し、後継の **QUANTUM** に移行した。
QUANTUM は Claude Code の `~/.claude/` に Markdown を置くだけで動く自律型マルチエージェント開発システムで、
別リポジトリ [quantum-harness](https://github.com/chichi1091/quantum-harness) で管理している。

### 概要

| 記号 | 役割 | 既定の担当モデル |
| ---- | ---- | ---- |
| TM | 議長: 計画・進行・裁定・ADR・Draft PR | Claude Code のメインセッション |
| TK | Bootstrap・設計・実装・修正 | サブエージェント `tk` (sonnet) |
| UT | テスト作成 / 検証実行 / 失敗ログ要約 | `ut` (haiku) / `ut-run.sh` (LLM なし) / Z.ai 標準 API |
| KN | 異種モデルによる差分レビュー (blocking 判定) | `kn-review.sh` → Antigravity CLI (`agy`) |

- 実装タスクを頼むと自動で QUANTUM モードに入り、TK → UT → KN のループを**最大3ラウンド**回して Draft PR まで作る
- 各フェーズで `▶ ROUND n/3 · Phase k · 役割 (provider:model) · 内容` を表示し、**どのモデルが何をしているか**が常に分かる
- 開始時 (Plan モード) と出荷時 (commit / push / PR) は必ずユーザーの承認を待つ

### セットアップ

```sh
git clone git@github.com:chichi1091/quantum-harness.git ~/Documents/projects/quantum-harness
cd ~/Documents/projects/quantum-harness
./install.sh --dry-run   # 張るリンクを確認
./install.sh             # ~/.claude/ にファイル単位で symlink (既存ファイルは backups/ へ退避)
```

外部モデル (agy / Z.ai) を使う場合は、`~/.claude/quantum/models.local.md` の台帳に
各社の規約を確認した日付を記入する (未記入の間は KN をスキップし、要約は haiku が担当する)。

### 使い方

| 操作 | 例 |
| ---- | ---- |
| 実装を頼む (自動で QUANTUM) | 「CSV エクスポート機能を追加して」 |
| 規模にかかわらず強制起動 | `/quantum ログイン画面にパスワード表示切替を追加` |
| 中断したところから再開 | `/quantum resume` |
| 環境診断 (agy・キー・台帳の状態) | `/quantum doctor` |
| 外部送信を止める (リポジトリ単位) | リポジトリ直下に `.quantum-no-kn` を置く |

質問や数行の修正は `MODE: LIGHT` として通常どおり即答する。詳細は quantum-harness の README を参照。

### 旧 Harness の扱い

`harness/` サブモジュールと `scripts/harness-sync.sh` は参照用に残しているが、
bootstrap / update からの自動配布と `make harness*` ターゲットは削除済み。
以下は旧構成の記録。

#### 各レイヤーの意味

| 用語 | 正体 | 例 |
| ---- | ---- | ---- |
| Harness | ツール非依存の共通資産。Single Source of Truth | `harness/rules/coding-standards.md` |
| Renderer | harness 資産を AI ごとの形式へ変換する純関数 (stdout へ生成) | `@import` 参照生成、TOML コマンド変換 |
| Artifacts | Renderer の生成物を置く検証用ディレクトリ (`.harness-staging/`) | apply 前に `make harness-diff` で確認 |
| Adapter | Artifacts を各 AI の適切な場所へ配置する (変換しない) | 手書きファイルはバックアップ退避後に配置 |
| Manifest | 配布定義。どの資産をどの renderer/adapter 経由でどこへ配るか | `harness/manifest.yaml` の `sync:` |

#### 設計思想

- **中立性**: harness 資産にはツール名・モデル名・絶対パスを書かない。
    束縛は manifest (配布先) と stow パッケージ (モデル・権限) が担う
- **生成・検証・配置の分離**: Renderer は Artifacts にのみ出力し、AI へ直接書かない。
    生成物には `DO NOT EDIT` ヘッダーが付き、手書きファイルと機械的に区別できる
- **追加のコスト最小化**: 新しい AI への対応は renderer 1ファイル + adapter 1ファイル +
    manifest へのエントリ追加のみ。既存の資産・層は一切変更しない

#### AGENTS.md の活用

プロジェクトルールの標準インターフェースとして AGENTS.md (agents.md 規格) を採用。
共通ルール (harness/rules) はグローバル指示ファイル経由で全 AI に配布され、
プロジェクトの AGENTS.md は各ツールが直接読む。2層が自動的にマージされる。

## 8. Make Commands

| コマンド | 用途 |
| ---- | ---- |
| `make help` | ターゲット一覧を表示 (make 引数なしでも同じ) |
| `make bootstrap` | セットアップ (冪等 / brew, AI CLI, stow, doctor 自動実行) |
| `make doctor` | 環境診断 (CLI / symlink / APIキー / git 設定) |
| `make validate` | 品質ゲート (check → test) |
| `make check` | 静的検査 (shellcheck / shfmt -d / markdownlint / yamllint) |
| `make test` | ユニットテスト (Golden / Parser / Pipeline) |
| `make format` | shfmt でスクリプトを整形 |
| `make lint` | shellcheck のみ (check の部分集合) |
| `make update` | dotfiles とツールチェーンを更新 (git pull + brew upgrade) |
| `make backup` | 管理対象ファイルのスナップショット |
| `make restore` / `make rollback` | 最新バックアップから復元 (確認プロンプトつき) |
| `make link` / `make unlink` | stow パッケージのリンク / 解除 |
| `make gui` | GUI アプリを導入 (Brewfile.gui / 任意) |
| `make ai` | AI CLI の初回ログイン手順を表示 |

## 9. Daily Workflow

設定を変更したときの標準フロー。

```text
harness/rules/*.md を編集
        │
        ▼
make format            スクリプトを触った場合のみ (shfmt 整形)
        │
        ▼
make validate          品質ゲート (check + test + harness + doctor)
        │
        ▼
make harness-diff      配置先への変更予定を事前確認
        │
        ▼
make harness-apply     各 AI へ反映
        │
        ▼
git add / commit / push
```

ポイント:

- `validate` を通るまでコミットしない (CI でも同じゲートを通す前提)
- `harness-diff` で「何が変わるか」を見てから `harness-apply` する
- stow 対象の静的設定 (opencode.json など) を変えた場合は `make link` も不要
    (symlink 経由で即時反映。AI 側の再起動のみ)

## 10. Mac Migration

新しい Mac への移行手順。

```text
1. git clone <repo> ~/projects/dotfiles
2. cd ~/projects/dotfiles && make bootstrap
3. 手動作業:
   - ~/.ssh/id_ed25519 (秘密鍵) を旧Macから安全に移行
   - ~/.env に APIキーを記入
   - 各 AI CLI でログイン (make ai で手順表示)
     * claude  → ブラウザ認証
     * codex   → codex login
     * gemini  → 起動して OAuth
     * opencode → opencode auth login
4. make doctor          すべて ✓ であることを確認
5. 完了
```

移行不要なもの: gh の認証 (`gh auth login` のやり直しのみ)、
iTerm2 のプロファイル (公式の設定フォルダ機能を使用)。

## 11. Troubleshooting

### Homebrew

- **`brew: command not found` (bootstrap 中)** — 公式スクリプトで自動導入される。
    失敗する場合はネットワーク経由で
    `curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh` を確認
- **`brew bundle` が重い** — bootstrap は `--no-upgrade` で不足分のみ導入。
    更新は `make update`

### Stow

- **`BUG in find_stowed_file` / リンク失敗** — `make doctor` の Stow セクションで
    「実ファイルがリンクを妨げています」が出ていないか確認。
    `make link` は退避を自動で行うが、手動リネームした場合は `make unlink` → `make link`
- **折りたたみリンクについて** — 本リポジトリは `--no-folding` で運用。
    AI ツールが設定ディレクトリへ書き込んでもリポジトリ内が汚染されない

### AI CLI

- **CLI が見つからない** — `make doctor` の CLI セクションで検出状態を確認。
    brew 以外の導入は bootstrap のフォールバック (公式インストーラ) を参照
- **生成物 (CLAUDE.md 等) が更新されない** — `make harness-apply` を実行。
    それでも変わらなければ `make harness-diff` で差分の有無を確認

### API Key

- **doctor が「未設定」を出す** — `~/.env` に `KEY=値` の形式で記入し、
    新しいシェルを開く (`~/.zshrc` が読み込む)。値は doctor に表示されない

### Symlink

- **リンク先がおかしい** — `make doctor` の Stow セクションで
    「リンク先が想定と異なります」を確認。`make unlink && make link` で張り直せる

### QUANTUM

- **KN が毎回スキップされる** — `/quantum doctor` で agy の有無と台帳の確認日を確認する。
    台帳が未記入・90日超だと外部送信しない仕様
- **指示が反映されない** — `ls -l ~/.claude/CLAUDE.md` が quantum-harness を指しているか確認し、
    違えば `./install.sh` を再実行する

### Harness (旧構成)

- **manifest を壊した** — `make validate` の yamllint が即座に検出する。
    `git diff harness/manifest.yaml` で差分を確認して復元
- **Golden test が失敗した** — renderer の出力が期待値と変わった。
    意図した変更なら `tests/run_tests.sh --update` で期待値を更新してレビュー

## 12. FAQ

**Q. バックアップはどこに作られる?**
`~/dotfiles-backup/YYYY-MM-DD_HHMMSS/` に時系列で蓄積される。
`bash scripts/backup.sh list` で一覧、`make rollback` で最新を復元。

**Q. APIキーを誤ってコミットしそうで怖い**
`.gitignore` が `*.env`・`auth.json`・`oauth*.json`・`hosts.yml` 等を包括的に除外している。
テンプレート (`.env.example`) のみ管理し、値は空。

**Q. harness のルールを変えたら各 AI にいつ反映される?**
import 方式 (Claude Code / Gemini CLI) は次セッションから自動反映。
連結方式 (Codex / OpenCode) は `make harness-apply` の再実行で反映。

**Q. 新しい AI ツールを追加したい**
`scripts/lib/renderers/<form>.sh` と `scripts/lib/adapters/<ai>.sh` を追加し、
`harness/manifest.yaml` にエントリを1行追加する。harness 資産は無変更。

**Q. Codex の trusted projects が消えた**
仕様。絶対パスは Mac 固有のため管理対象外 (`codex/.codex/config.toml` に明記)。
プロジェクトを開いた際に再承認する。

**Q. Gemini CLI のテーマ等は?**
`gemini/.gemini/settings.json` で管理。OAuth 認証情報 (oauth_creds.json) は管理外。

**Q. `make gui` は必須?**
任意。GUI アプリ (iTerm2 / VS Code 等) は手動インストール済み環境との競合を避けるため、
bootstrap から分離している。

## 13. Design Principles

| 原則 | 実装 |
| ---- | ---- |
| Source of Truth | 共通資産は harness/ に1つだけ。AI 固有値は stow パッケージに1つだけ |
| Separation of Concerns | Renderer (変換) / Artifacts (検証) / Adapter (配置) / stow (静的設定) を完全分離 |
| Idempotency | 全運用コマンドは再実行で同じ状態に収束 (退避・比較・スキップにより保証) |
| Reproducibility | clone 先に依存しない絶対パス解決。E2E でクリーン環境を検証 |
| Security by Default | 秘密情報のリポジトリ混入を .gitignore とレイヤー分離で二重防御 |
| Convention over Configuration | manifest 1エントリ + renderer/adapter 各1ファイルで新ツール対応 |

## 14. Roadmap

- **CI (GitHub Actions)**: `make validate` を push / PR で実行する
    validate.yml (`.github/workflows/` に前提ドキュメントを配置済み)
- **harness-export.sh**: プロジェクト単位の配布 (Cursor / Windsurf / Roo Code 向け)
- **エディタ AI 対応**: Cursor / Windsurf / Continue / Amp / Roo Code への renderer + adapter
- **Adapter Unit Test**: `tests/adapter_test.sh` の追加 (ヘルパーは準備済み)
- **ルールの充実**: harness/rules へ review-checklist / security-checklist 等を追加

## 15. Verified Environment

以下の環境で E2E (クリーン clone → bootstrap → doctor → harness → apply → 再 doctor) を実施し、
全工程 exit 0・doctor エラーゼロを確認済み。

| 環境 | バージョン |
| ---- | ---- |
| macOS | 15.6.1 (Sequoia) / Apple Silicon |
| OpenCode | 1.18.21 (anomalyco/tap) |
| Claude Code | 2.1.205 (cask) |
| Codex | 0.144.5 (cask) |
| Gemini CLI | 0.46.0 (brew) |
| Homebrew | 6.0.18 |
| GNU Stow | 2.4.1 |
| Git | 2.55.0 |
| gh | 2.96.0 |
| shellcheck / shfmt | 0.11.0 / 3.13.1 |

シェル互換: bash / zsh / dash (`/bin/sh`) の3シェルで全運用スクリプトの動作を確認。

---

License: 個人利用を想定した設定集のため、現時点でライセンスファイルは付与していない。
