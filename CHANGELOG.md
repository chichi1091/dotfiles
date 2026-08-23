# Changelog

このプロジェクトの変更点をフェーズ単位で記録する。
形式は [Keep a Changelog](https://keepachangelog.com/ja/1.1.0/) に準拠し、
バージョン番号は [Semantic Versioning](https://semver.org/lang/ja/) に従う。

## [Unreleased]

### Planned

- CI (GitHub Actions validate.yml) の追加
- harness-export.sh の実装 (Cursor / Windsurf / Roo Code 向け)
- Adapter Unit Test の追加

## [1.0.0-rc1] - 2026-08-23

最初のリリース候補。AI コーディング環境 (OpenCode / Claude Code / Codex / Gemini CLI)
を含む macOS 開発環境を `git clone` + `make bootstrap` で再現する。

### Added

#### 基本構成 (Phase 1)

- `.gitignore`: 認証情報 (`*.env`, `auth.json`, `oauth*.json`, `hosts.yml`, `.claude.json`) と
    自動生成物 (cache / log / history / session / sqlite) の防御線
- `.env.example`: APIキーテンプレート (値は空 / 取得先URLつき)
- `Makefile`: 全 make コマンドの入口

#### 共通ライブラリと品質基盤 (Phase 1.5)

- `scripts/lib/`: colors.sh (TTY/NO_COLOR 自動判定), log.sh (info/success/warn/error/step/debug),
    common.sh (backup_file, ensure_env_file, cmd_exists 等)
- バックアップ設計: `~/dotfiles-backup/YYYY-MM-DD_HHMMSS/` へ時系列退避、
    1実行中は同一タイムスタンプを共有
- `.shellcheckrc`: プロジェクト共通の ShellCheck 設定

#### Harness Engineering (Phase 1.7 / 1.8)

- `harness/`: manifest.yaml + VERSION (SemVer) + 6ディレクトリ
    (rules / agents / prompts / workflows / contexts / templates)、全 Markdown に Front Matter
- 3層パイプライン: Harness → Renderer → Artifacts (`.harness-staging/`) → Adapter → Target AI
- Renderer 6種: claude-md / gemini-md (@import 生成)、agents-md (Front Matter 剥離連結)、
    claude-agent / claude-command / gemini-command (TOML 変換)
- Adapter 4種 + 共通配置ヘルパー: 冪等スキップ・手書きファイルのバックアップ退避・
    symlink 安全置換・アトミック配置
- 生成物へ `DO NOT EDIT` ヘッダー付与 (手書きファイルとの機械的判別)

#### 運用スクリプト (Phase 2)

- `bootstrap.sh`: 7ステップの冪等セットアップ
    (Homebrew → Brewfile → AI CLI フォールバック → Oh My Zsh → 退避+stow → `~/.env` 生成 →
    harness apply)。完了時に banner + doctor 自動実行
- `doctor.sh`: 環境診断 (CLI 8種+バージョン / stow symlink / APIキー設定有無 / git 設定)。
    `--harness-only` で OS 非依存の CI 向け診断
- `backup.sh`: スナップショット型バックアップ + `list` + `restore`
    (復元時の symlink 解除によるリポジトリ実体保護、復元前の安全スナップショット)
- `update.sh`: git pull → brew update/upgrade → bundle → harness 再生成
- `link.sh` / `unlink.sh`: stow 単体操作 (`--no-folding` 固定)

#### stow パッケージ (Phase 3)

- OS・開発環境: zsh (.zshrc の APIキー除去→`~/.env` 移行を含む) / git / ssh / config
    (karabiner, gh)
- AI 設定: claude (settings, statusline, scripts×6) / codex (model 設定のみ) / gemini / opencode
    (エージェント定義, TUI プラグイン)

#### AI CLI 導入 (Phase 4)

- `Brewfile`: 手書き管理 (dump 不使用)。カテゴリ別 (Core / Development / AI / Utilities)
- `Brewfile.gui`: GUI を分離し `make gui` で任意適用
- AI CLI フォールバック: brew で導入できない場合に公式インストーラで導入
    (Claude Code / Codex / OpenCode は curl、Gemini CLI は npm)

#### 品質ゲート (Phase 1.9)

- `make check`: shellcheck / shfmt -d / markdownlint-cli2 / yamllint
- `make test`: Golden Test (renderer 6種, fixture VERSION 固定で本資産に非依存) /
    Manifest Parser Test (正常・破損・不存在) / Pipeline Test — 計 26 アサート
- `make validate`: check → test → harness → doctor --harness-only の逐次ゲート (CI 利用可)
- `make harness-diff`: Artifacts と配置先の差分表示 (`No changes` 対応)
- `make rollback`: `backup.sh restore` 経由の最新バックアップ復元 (重複実装なし)
- `.markdownlint-cli2.yaml` / `.yamllint.yaml`: 検査設定
- `.github/workflows/README.md`: 将来の CI 追加前提を明記

### Security

- APIキーのハードコードを `.zshrc` から除去し `~/.env` (600, Git 管理外) へ移行
- 秘密情報のコミット防止を .gitignore とレイヤー分離 (生成物と手書きの分離) で二重防御
- 機密スキャン (sk- / AIza / ghp_ / Bearer パターン) を全管理対象に実施済み

### Verified

- E2E: クリーン clone → `make bootstrap` → doctor → harness → apply → 再 doctor で
    全工程 exit 0・doctor エラーゼロを確認 (2回実施)
- 冪等性: bootstrap / link / harness-apply / test / validate の再実行安全性を確認
- シェル互換: bash / zsh / dash (`/bin/sh`) で全運用スクリプトが動作
- 破損系: manifest 構文破壊 (validate exit 2)、version 行破壊 (doctor exit 1)、
    Artifacts 未生成 (警告のみ) の挙動を確認

[Unreleased]: https://github.com/compare/HEAD
[1.0.0-rc1]: https://github.com/releases/tag/v1.0.0-rc1
