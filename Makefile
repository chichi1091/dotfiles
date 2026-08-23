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
doctor: ## 環境診断を実行する (現状は Harness のみ、Phase 2 で拡張)
	@$(SHELL) $(DOTFILES_DIR)/scripts/doctor.sh
