# GitHub Workflows (将来追加予定)

このディレクトリには CI ワークフローを追加する。

## 追加予定のワークフロー

### validate.yml (v1.0.0 後)

push / pull_request 时に `make validate` を実行する:

```yaml
name: validate
on:
  push:
  pull_request:

jobs:
  validate:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - name: Install tools
        run: |
          sudo apt-get update
          sudo apt-get install -y shellcheck
          # shfmt / markdownlint-cli2 / yamllint を導入
      - name: Validate
        run: make validate
```

`make validate` は `doctor --harness-only` により OS 非依存で実行できる
構成になっているため、CI (ubuntu) でもそのまま動作する。

## 方針

- CI で実行するのは `make validate` のみ (ローカルと同じ品質ゲート)
- `make bootstrap` は実行しない (HOME への反映を伴うため)
