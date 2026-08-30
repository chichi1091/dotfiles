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

# 整形・検査対象のシェルスクリプト (scripts/ + tests/)
SHELL_SCRIPTS  := $(shell find scripts tests -name '*.sh' -type f 2>/dev/null)

# Harness manifest パスを動的に決定
HARNESS_DIR := $(DOTFILES_DIR)/harness
SCRIPTS_DIR := $(DOTFILES_DIR)/scripts

GET_MANIFEST_PATH = bash -c '\
if [ -f "$(HARNESS_DIR)/manifest.yaml" ]; then \
  echo "$(HARNESS_DIR)/manifest.yaml"; \
elif [ -f "$(HARNESS_DIR)/.git" ] && grep -q "gitdir:" "$(HARNESS_DIR)/.git" 2>/dev/null; then \
  if [ -f "$(SCRIPTS_DIR)/harness-manifest.yaml" ]; then \
    echo "$(SCRIPTS_DIR)/harness-manifest.yaml"; \
  elif [ -f "$(DOTFILES_DIR)/harness.backup/manifest.yaml" ]; then \
    echo "$(DOTFILES_DIR)/harness.backup/manifest.yaml"; \
  else \
    echo "ERROR: No manifest found" >&2; exit 1; \
  fi; \
elif [ -f "$(DOTFILES_DIR)/harness.backup/manifest.yaml" ]; then \
  echo "$(DOTFILES_DIR)/harness.backup/manifest.yaml"; \
else \
  echo "ERROR: No manifest found" >&2; exit 1; \
fi'

MANIFEST_PATH := $(shell $(GET_MANIFEST_PATH))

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

# --- 品質ゲート ------------------------------------------------

.PHONY: check
check: ## 静的検査 (shellcheck / shfmt -d / markdownlint / yamllint)
	@command -v shellcheck >/dev/null 2>&1 || { echo "shellcheck がありません: brew install shellcheck"; exit 1; }
	@shellcheck $(SHELL_SCRIPTS) && echo "shellcheck: OK"
	@command -v shfmt >/dev/null 2>&1 || { echo "shfmt がありません: brew install shfmt"; exit 1; }
	@shfmt -d -i 2 -ci $(SHELL_SCRIPTS) && echo "shfmt: OK (差分なし)"
	@command -v markdownlint-cli2 >/dev/null 2>&1 || { echo "markdownlint-cli2 がありません: brew install markdownlint-cli2"; exit 1; }
	@markdownlint-cli2 && echo "markdownlint: OK"
	@command -v yamllint >/dev/null 2>&1 || { echo "yamllint がありません: brew install yamllint"; exit 1; }
	@yamllint $(MANIFEST_PATH) && echo "yamllint: OK"

.PHONY: test
test: ## ユニットテスト (Golden / Parser / Pipeline)
	@$(SHELL) $(DOTFILES_DIR)/tests/run_tests.sh

.PHONY: validate
validate: check test harness ## 品質ゲート (check -> test -> harness -> doctor)
	@$(SHELL) $(DOTFILES_DIR)/scripts/doctor.sh --harness-only
	@echo "validate: 全ゲート合格"

.PHONY: harness
harness: ## Harness を Artifacts まで生成する (AI へは配置しない)
	@$(SHELL) $(DOTFILES_DIR)/scripts/harness-sync.sh

.PHONY: harness-apply
harness-apply: ## Artifacts を各AIへ反映する (生成 + 配置)
	@$(SHELL) $(DOTFILES_DIR)/scripts/harness-sync.sh --apply

.PHONY: harness-diff
harness-diff: ## Artifacts と配置先の差分を表示する (apply 前の確認)
	@$(SHELL) $(DOTFILES_DIR)/scripts/harness-sync.sh --diff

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

.PHONY: rollback
rollback: restore ## 最新バックアップから復元する (restore の別名)

.PHONY: link
link: ## stow パッケージを $HOME へリンクする
	@$(SHELL) $(DOTFILES_DIR)/scripts/link.sh

.PHONY: unlink
unlink: ## stow パッケージのリンクを解除する
	@$(SHELL) $(DOTFILES_DIR)/scripts/unlink.sh

.PHONY: ai
ai: ## AI CLI の初回ログイン手順を表示する
	@$(SHELL) -c '. $(DOTFILES_DIR)/scripts/lib/common.sh && . $(DOTFILES_DIR)/scripts/lib/ai.sh && ai_auth_guide'