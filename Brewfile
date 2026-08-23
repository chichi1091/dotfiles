# ============================================================
# Brewfile - CLI パッケージ定義 (手書き管理)
# ============================================================
# 運用ルール:
#   - brew bundle dump は使わない (自動生成するとレビュー不能になるため)
#   - 追加・削除はこのファイルを直接編集してコミットする
#   - GUI アプリは Brewfile.gui で管理する (make gui で適用)
#
# 適用:
#   make bootstrap          (Brewfile も適用される / 不足分のみ)
#   brew bundle --file ./Brewfile
# ============================================================

# --- Tap ------------------------------------------------------
# OpenCode 公式 tap (homebrew/core 版より更新が速いため公式推奨)
tap "anomalyco/tap"

# --- Core: dotfiles の動作に必須 -------------------------------
brew "git"
brew "gh"
brew "stow"             # 設定ファイルのシンボリックリンク管理
brew "shellcheck"       # make check / lint
brew "shfmt"            # make format / check
brew "markdownlint-cli2" # make check (Markdown 静的検査)
brew "yamllint"         # make check (YAML 静的検査)
brew "ripgrep"          # AI CLI の検索バックエンド

# --- Development: 言語・ランタイム ------------------------------
brew "nodebrew"    # Node.js のバージョン管理 (~/.nodebrew)
brew "python@3.14"

# --- AI: コーディングエージェント --------------------------------
# 注意: brew で導入できない環境では bootstrap.sh が公式
#       インストーラによるフォールバックを行う
brew "gemini-cli"                 # Google Gemini CLI
brew "anomalyco/tap/opencode"     # OpenCode (公式tap)
cask "claude-code"                # Anthropic Claude Code
cask "codex"                      # OpenAI Codex CLI

# --- Utilities: 作業補助 ----------------------------------------
brew "awscli"
brew "ffmpeg-full"
