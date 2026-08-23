# ============================================================
# dotfiles Makefile
# ============================================================
# 使い方:
#   make help       ターゲット一覧を表示
#   make format     シェルスクリプトを shfmt で整形
#   make lint       shellcheck で静的解析
#
# ※ bootstrap / doctor / link / unlink / update / ai ターゲットは
#   Phase 2 (scripts/) の実装時に追加される
# ============================================================

SHELL := /bin/bash

# この Makefile があるディレクトリ = dotfiles リポジトリのルート
DOTFILES_DIR   := $(patsubst %/,%,$(dir $(abspath $(lastword $(MAKEFILE_LIST)))))
STOW_TARGET    := $(HOME)
STOW_PACKAGES  := zsh git ssh config claude codex gemini opencode

# 整形・検査対象のシェルスクリプト
SHELL_SCRIPTS  := $(shell find scripts -name '*.sh' -type f 2>/dev/null)

.DEFAULT_GOAL := help

.PHONY: help
help: ## ターゲット一覧を表示
	@echo "dotfiles - 利用可能なターゲット:"
	@grep -E '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-12s\033[0m %s\n", $$1, $$2}'

.PHONY: format
format: ## シェルスクリプトを shfmt で整形する
	@command -v shfmt >/dev/null 2>&1 || { \
		echo "shfmt がインストールされていません"; \
		echo "インストール: brew install shfmt"; \
		exit 1; \
	}
	@shfmt -w -i 2 -ci $(SHELL_SCRIPTS) && echo "整形完了: $(SHELL_SCRIPTS)"

.PHONY: lint
lint: ## shellcheck で静的解析を行う
	@command -v shellcheck >/dev/null 2>&1 || { \
		echo "shellcheck がインストールされていません"; \
		echo "インストール: brew install shellcheck"; \
		exit 1; \
	}
	@shellcheck $(SHELL_SCRIPTS) && echo "lint 合格"

.PHONY: harness
harness: ## Harness を Artifacts まで生成する (AI へは配置しない)
	@$(SHELL) $(DOTFILES_DIR)/scripts/harness-sync.sh

.PHONY: harness-apply
harness-apply: ## Artifacts を各AIへ反映する (生成 + 配置)
	@$(SHELL) $(DOTFILES_DIR)/scripts/harness-sync.sh --apply

.PHONY: doctor
doctor: ## 環境診断を実行する (--harness-only は scripts/doctor.sh 直実行)
	@$(SHELL) $(DOTFILES_DIR)/scripts/doctor.sh

.PHONY: bootstrap
bootstrap: ## セットアップを実行する (冪等 / brew, stow, harness, doctor)
	@$(SHELL) $(DOTFILES_DIR)/scripts/bootstrap.sh

.PHONY: gui
gui: ## GUI アプリを導入する (Brewfile.gui / 任意)
	@brew bundle --file $(DOTFILES_DIR)/Brewfile.gui

.PHONY: update
update: ## dotfiles とツールチェーンを更新する
	@$(SHELL) $(DOTFILES_DIR)/scripts/update.sh

.PHONY: backup
backup: ## 管理対象ファイルをバックアップする
	@$(SHELL) $(DOTFILES_DIR)/scripts/backup.sh

.PHONY: restore
restore: ## 最新バックアップから復元する
	@$(SHELL) $(DOTFILES_DIR)/scripts/backup.sh restore

.PHONY: link
link: ## stow パッケージを $HOME へリンクする
	@$(SHELL) $(DOTFILES_DIR)/scripts/link.sh

.PHONY: unlink
unlink: ## stow パッケージのリンクを解除する
	@$(SHELL) $(DOTFILES_DIR)/scripts/unlink.sh

.PHONY: ai
ai: ## AI CLI の初回ログイン手順を表示する
	@$(SHELL) -c '. $(DOTFILES_DIR)/scripts/lib/common.sh && . $(DOTFILES_DIR)/scripts/lib/ai.sh && ai_auth_guide'
