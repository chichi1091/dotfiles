---
id: prompts/commit-message
title: Commit Message Template
scope: global
targets:
  - claude
  - codex
  - gemini
  - opencode
version: 1.0.0
---

# Commit Message

Conventional Commits 形式でコミットメッセージを作成する:

    <type>(<scope>): <subject>

    <body>

- type: feat / fix / docs / refactor / test / chore
- subject: 変更内容を50字以内で命令形で記述する
- body: 「なぜ変更したか」を記述する (What は diff が示す)
