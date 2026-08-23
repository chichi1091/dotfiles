# Release Checklist

RC / 正式リリース前に必ず実施する品質確認手順。

## 1. 品質ゲート (必須)

すべて exit 0 であること。

```bash
make format    # 整形 (差分が出たらコミットに含める)
make validate  # check + test + harness + doctor --harness-only
make doctor    # 実環境の全診断 (CLI / symlink / APIキー / git 設定)
```

確認ポイント:

- [ ] `make check` の 4 種の静的検査がすべて OK
- [ ] `make test` の全アサートが合格 (Golden / Parser / Pipeline)
- [ ] `make doctor` でエラー (✗) が 0 件
    (APIキー未設定の警告 ⚠ は利用判断により許容)

## 2. E2E 検証 (必須)

クリーンな clone から環境が再現できること。

```bash
# 一時ディレクトリへ clone (URL は実際のリモートで置換)
git clone <repo-url> /tmp/e2e-dotfiles
cd /tmp/e2e-dotfiles

make bootstrap      # エラーなく完了すること
make doctor         # exit 0 であること
make harness        # 7 エントリ render されること
make harness-diff   # "No changes" であること (bootstrap 直後)
make bootstrap      # 再実行しても exit 0 (冪等性)

# 検証後は必ず本番リポジトリへ復元
cd <本番のパス> && bash scripts/link.sh && make harness-apply
make doctor         # 復元を確認
rm -rf /tmp/e2e-dotfiles
```

確認ポイント:

- [ ] clone → bootstrap のみでエラーなし
- [ ] bootstrap 完了時に "Bootstrap Complete" banner と doctor が自動表示される
- [ ] stow リンク 8 パッケージすべて linked
- [ ] 生成物の `@import` パスが clone 先の絶対パスに解決されている
- [ ] bootstrap 再実行で退避 0 件・生成物「変更なし」(冪等性)

## 3. セキュリティ確認 (必須)

```bash
# 機密パターンのスキャン (何も出力されないこと)
grep -rnE "(sk-[A-Za-z0-9]{10}|AIza[A-Za-z0-9_-]{10}|ghp_[A-Za-z0-9]|\
Bearer [A-Za-z0-9]{15})" \
  --exclude-dir=.git --exclude-dir=.harness-staging --exclude-dir=node_modules .

# gitignore の防御確認 (すべて無視されること)
git check-ignore -v .env auth.json oauth_creds.json hosts.yml

# 管理対象に .env (値入り) が含まれていないこと
git ls-files | grep -E "\.env$" | grep -v example || true
```

確認ポイント:

- [ ] 機密スキャンで検出なし
- [ ] `git ls-files` に値入りの env / 認証ファイルが存在しない
- [ ] `~/.env` のパーミッションが 600

## 4. Harness 整合性 (必須)

```bash
make harness-diff   # 意図した差分のみであること
make harness-apply
make harness-diff   # "No changes" になること
```

確認ポイント:

- [ ] `harness/VERSION` と `manifest.yaml` の version が一致
- [ ] CHANGELOG.md のバージョン見出しと一致
- [ ] 生成物すべてに `DO NOT EDIT` ヘッダーが付与されている

## 5. シェル互換 (必須)

```bash
for sh in bash zsh /bin/sh; do
  $sh tests/run_tests.sh || exit 1
  $sh scripts/doctor.sh --harness-only || exit 1
done
```

確認ポイント:

- [ ] bash / zsh / dash (`/bin/sh`) の全てでテストと診断が成功

## 6. ドキュメント整合 (必須)

- [ ] README の「Make Commands」が `make help` の実出力と一致
- [ ] README に未実装機能を記載していない (Roadmap には書ける)
- [ ] CHANGELOG にリリース内容が反映されている
- [ ] Verified Environment のバージョンが現行と一致

## 7. リリース作業 (rc の場合)

```bash
# タグ付け
git tag -a v1.0.0-rc1 -m "Release candidate 1"
git push origin main --tags
```

- [ ] タグが Semantic Versioning に従っている (`vMAJOR.MINOR.PATCH[-rcN]`)
- [ ] GitHub Release (任意) の本文に CHANGELOG の該当セクションを転記

## 8. リリース後の確認

- [ ] `git clone` (新規 clone) から `make bootstrap` が成功
- [ ] CI を導入済みなら workflow が green
