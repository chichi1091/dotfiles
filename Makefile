# ============================================================
# dotfiles Makefile
# ============================================================
# 使い方:
#   make help       ターゲット一覧を表示
#
# ※ bootstrap / doctor / link / unlink / update / ai ターゲットは
#   Phase 2 (scripts/) の実装時に追加される
# ============================================================

SHELL := /bin/bash

# この Makefile があるディレクトリ = dotfiles リポジトリのルート
DOTFILES_DIR   := $(patsubst %/,%,$(dir $(abspath $(lastword $(MAKEFILE_LIST)))))
STOW_TARGET    := $(HOME)
STOW_PACKAGES  := zsh git ssh config claude codex gemini opencode

.DEFAULT_GOAL := help

.PHONY: help
help: ## ターゲット一覧を表示
	@echo "dotfiles - 利用可能なターゲット:"
	@grep -E '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-12s\033[0m %s\n", $$1, $$2}'
