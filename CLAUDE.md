# CLAUDE.md — mtb-plugin-pro

mtb の拡張 `mtb-pro`。MT プラグイン MtbPro（`../mt-plugin-mtb-pro`）の18本の
エンドポイント（管理画面でしかできなかった操作16本＋監査ログを読む2本）にコマンドを与える。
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
  外したのは、規則どおりだと意味を取り違える次の3組だけ:

  | パス | 規則どおり | 採った名前 | 理由 |
  | --- | --- | --- | --- |
  | `GET /sites/{id}/themeExportSettings` | `list` | `get` | 1件を返す。コレクションではない |
  | `GET /sites/{id}/dataApi` | `list` | `get` | 同上 |
  | `POST /users/{id}/apiPassword/issue` | `issue create` | `api-password issue` | 末尾の動詞 issue が本体の動詞表に無い |

- 新しい中間ノードは `groups` に書く。書かないと読み込まれない
- **`file` と `path` を本文に持つと `--dir` が付く**（mtb が1ファイルずつ階層を写して送る）。
  テーマとサイトのファイルはこの形にしてある。`--replace`（同名アセットを消す）は
  mtb 側でアセットのアップロードにだけ付くようにしてある
- パスパラメータの説明は mtb 本体の定義と同じ文言にそろえる

## 確認

```bash
make validate
MTB_EXTENSIONS_PATH=$PWD mtb extensions check mtb-pro
MTB_EXTENSIONS_PATH=$PWD mtb llm | sed -n '/^# 拡張: mtb-pro/,/^# コマンドカタログ/p'
```

実機での通し確認の手順は MT 側の CLAUDE.md にある。
