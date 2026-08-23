#!/bin/sh
# ============================================================
# bootstrap.sh - 新規Mac / 再セットアップ用の初期化 (冪等)
# ============================================================
# 処理:
#   1. Homebrew の確認 (未導入なら公式スクリプトで導入 / macOSのみ)
#   2. Brewfile の適用 (存在する場合)
#   3. Oh My Zsh の導入 (.zshrc が参照するため / git clone のみ)
#   4. 既存ファイルの退避 + stow によるリンク
#   5. ~/.env の生成 (.env.example から / 値は空)
#   6. Harness の生成と各AIへの反映
#   完了後: Bootstrap Complete 表示 + doctor による診断
#
# 冪等性: 何度実行しても同じ状態になる
#   - 導入済みのものはスキップ
#   - stow 前に既存実ファイルは ~/dotfiles-backup/ へ退避
#   - Harness 生成物は内容比較により変更時のみ配置
# ============================================================
set -eu

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=scripts/lib/common.sh
. "$SCRIPT_DIR/lib/common.sh"
# shellcheck source=scripts/lib/stow.sh
. "$SCRIPT_DIR/lib/stow.sh"
# shellcheck source=scripts/lib/ai.sh
. "$SCRIPT_DIR/lib/ai.sh"

REPO_DIR="$(dotfiles_repo_dir)"

log_step "dotfiles bootstrap"
log_info "リポジトリ: $REPO_DIR"

# --- 1. Homebrew ----------------------------------------------
log_step "1/7 Homebrew"

ensure_homebrew() {
  if cmd_exists brew; then
    log_success "Homebrew: $(brew --version 2>/dev/null | head -n 1)"
    return 0
  fi
  if ! is_darwin; then
    log_error "Homebrew が見つかりません (macOS 以外では自動導入しません)"
    return 1
  fi
  log_info "Homebrew をインストールします (公式スクリプト)"
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  # このセッション内で brew を使えるようにする (通常は stow 後の .zprofile が担う)
  if [ -x /opt/homebrew/bin/brew ]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
  elif [ -x /usr/local/bin/brew ]; then
    eval "$(/usr/local/bin/brew shellenv)"
  fi
  if cmd_exists brew; then
    log_success "Homebrew を導入しました"
  else
    log_error "Homebrew の導入に失敗しました"
    return 1
  fi
}

ensure_homebrew

# --- 2. Brewfile ----------------------------------------------
log_step "2/7 Brewfile"
if [ -f "$REPO_DIR/Brewfile" ]; then
  log_info "brew bundle を実行します"
  # --no-upgrade: 不足分のみ導入する (既存の更新は make update が担う)
  # GUI アプリは Brewfile.gui (make gui) で任意適用
  brew bundle --file "$REPO_DIR/Brewfile" --no-upgrade
  log_success "brew bundle 完了"
else
  log_info "Brewfile がまだありません (スキップ)"
fi

# --- 3. AI CLI フォールバック ---------------------------------
log_step "3/7 AI CLI フォールバック"
# brew で導入できなかった AI CLI を公式インストーラで導入する
# (すべて導入済みなら何もしない / 冪等)
if ! ai_install_fallbacks; then
  log_warn "一部の AI CLI が導入できませんでした (ログを確認してください)"
fi

# --- 4. Oh My Zsh ---------------------------------------------
log_step "4/7 Oh My Zsh"
if [ -d "$HOME/.oh-my-zsh" ]; then
  log_success "Oh My Zsh: 導入済み"
else
  # インストーラを使わずクローンのみ行う
  # (インストーラは ~/.zshrc を上書きするが、.zshrc は stow で管理するため)
  log_info "Oh My Zsh をクローンします"
  git clone --depth=1 https://github.com/ohmyzsh/ohmyzsh.git "$HOME/.oh-my-zsh"
  log_success "Oh My Zsh を導入しました"
fi

# --- 4. stow ---------------------------------------------------
log_step "5/7 Stow"
if ! cmd_exists stow; then
  log_info "stow をインストールします"
  brew install stow
fi
stow_prepare
stow_apply

# --- 5. 環境変数テンプレート -----------------------------------
log_step "6/7 環境変数テンプレート"
ensure_env_file

# --- 6. Harness ------------------------------------------------
log_step "7/7 Harness"
"$SCRIPT_DIR/harness-sync.sh" --apply

# --- 完了 ------------------------------------------------------
log_banner "Bootstrap Complete"
ai_auth_guide
log_info "診断を実行します"
if ! "$SCRIPT_DIR/doctor.sh"; then
  log_warn "doctor がエラーを検出しました (上の出力を確認してください)"
fi
