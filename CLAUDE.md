# CLAUDE.md — mtb-plugin-pro

mtb の拡張 `mtb-pro`。MT プラグイン MtbPro（`../mt-plugin-mtb-pro`）の25本の
エンドポイント（管理画面でしかできなかった操作16本・監査ログを読む2本・Movable Type Advanced の利用者の一括処理と LDAP の4本・開いているエンドポイントを読む1本・移行のための ID を保った書き込み2本）にコマンドを与える。
**商用パッケージ**（mtb 本体は OSS）。ライセンス表記を MIT に戻さないこと。**コードは無く、宣言だけ**（JSON と Markdown）。
読み込むのは mtb の `internal/extension`、仕組みは mtb の README「拡張」と CLAUDE.md「拡張」。

リポジトリ名は「CLI のプラグイン」と呼んだ名残で `mtb-plugin-…` だが、mtb の中では
**拡張（extension）**と呼ぶ（`mtb plugins` が MT のプラグイン操作としてすでにあるため）。

## 変えたら揃えるもの

**MT プラグインと2つで1組。** 片方だけ直すと、エラーにならずに食い違う。

| 変えたもの | 揃えるもの |
| --- | --- |
| エンドポイント（MT 側の config.yaml） | `spec.json`・`mtb-extension.json` の `requires.endpoints`・MT 側の `OpenAPI.pm` |
| パラメータ・権限・挙動 | `spec.json` の説明・`llm.md`・`plugins/mtb-pro/skills/mtb-pro/SKILL.md` |
| 版 | `mtb-extension.json` の `version` と `plugins/mtb-pro/.claude-plugin/plugin.json` の `version`（同じ値）。MT 側を上げたら `requires.mtPlugin.version` |

③ LLM ナレッジはここでは `llm.md` と SKILL.md。人が読む README より先に古くなる。

## 定義の書き方

- **コマンド名は mtb の生成コマンドと同じ規則**（mtb の `internal/llmdocs/10-endpoints.md`）。
  外したのは、規則どおりだと意味を取り違える次のものだけ:

  | パス | 規則どおり | 採った名前 | 理由 |
  | --- | --- | --- | --- |
  | `GET /sites/{id}/themeExportSettings` | `list` | `get` | 1件を返す。コレクションではない |
  | `GET /sites/{id}/dataApi` | `list` | `get` | 同上 |
  | `POST /users/{id}/apiPassword/issue` | `issue create` | `api-password issue` | 末尾の動詞 issue が本体の動詞表に無い |
  | `GET /directory` | `list` | `get` | 1件（設定の診断）を返す |
  | `POST /directory/synchronize` | `synchronize create` | `synchronize` | 末尾の動詞。本体の `users synchronize` にそろえる |
  | `GET /endpointPolicy` | `list` | `get` | 1件（設定）を返す |
| `POST /objects/sync` | `sync create` | `objects sync` | 末尾の動詞。作成ではなく比べて合わせる |
| `POST /sites/{id}/assets/{id}/restoreFile` | `restore-file create` | `sites assets restore-file` | 末尾の動詞（`replace` にそろえる） |
  | `GET /users/bulk` / `POST /users/bulk` | `bulk list` / `bulk create` | `bulk export` / `bulk import` | 一覧でも作成でもない（行の書き出しと、登録・更新・削除の取り込み） |

- 新しい中間ノードは `groups` に書く。書かないと読み込まれない
- **`file` と `path` を本文に持つと `--dir` が付く**（mtb が1ファイルずつ階層を写して送る）。
  テーマとサイトのファイルはこの形にしてある。`--replace`（同名アセットを消す）は
  mtb 側でアセットのアップロードにだけ付くようにしてある
- パスパラメータの説明は mtb 本体の定義と同じ文言にそろえる

## テスト

**変えたら `make test`**（validate --strict・dry-run・contract）。本物の MT に触れる環境があれば
`MTB_PROFILE=<管理者のプロファイル> make e2e` も。

- **コマンドを足したら `tests/dry-run.txt` に1件足す。** 期待値を直すときは
  `UPDATE=1 python3 tests/dry_run.py` で書き直し、**差分を読んでから**コミットする
  （書き直しは何でも通してしまう）
- **contract が落ちたら、どちらのリポジトリが正しいかを決めてから直す。** 拡張の定義を
  プラグインに合わせるのか、プラグインを直すのか。黙って片方を合わせない
- contract の「パラメータを読んでいない」は、プラグインが `param('x')`・手助けの関数
  （`json_param($app, 'x')`）・対応表（`[ x => 'col' ]`）のどれでも読まない名前を指す。
  新しい読み方を足したら `read_param_names` も直す（自己テストあり）
- **想定と実物のずれは単体テストでは見つからない。** 本物の MT でユースケースをなぞった記録が
  `tests/SCENARIOS.md`（見つかったことと直したところ）。挙動を直したら e2e に回帰を足す
- **Movable Type Advanced が要るもの（`directory`・`users bulk`）は CI では確かめられない**（CI の MT は GitHub 版で
  Enterprise.pack が無い）。`make e2e-mta` を `../mt-launcher` の MTA に向けて流す（MT 認証と LDAP の2つ。`./launcher up mta && ./launcher up mta-ldap --keep`）
- e2e は Webサービスパスワードの再発行を、`E2E_OTHER_USER_ID` を渡したときだけ試す
  （自分の分を再発行するとプロファイルのパスワードが無効になる）

## 確認

```bash
make test
MTB_EXTENSIONS_PATH=$PWD mtb extensions check mtb-pro
MTB_EXTENSIONS_PATH=$PWD mtb llm | sed -n '/^# 拡張: mtb-pro/,/^# コマンドカタログ/p'
```
