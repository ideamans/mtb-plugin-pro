# mtb-plugin-pro

[mtb](https://github.com/ideamans/movable-type-builder-cli)（Movable Type Builder CLI）の拡張です。
MT プラグイン [MtbPro](https://github.com/ideamans/mt-plugin-mtb-pro) が足す
「管理画面でしかできなかった操作」のエンドポイントに、mtb のコマンドを生やします。

| やりたいこと | コマンド |
| --- | --- |
| 記事・ウェブページの作成者を変える | `mtb sites entries author update` / `mtb sites pages author update` |
| テーマを MT に入れる（ディレクトリごと） | `mtb themes files upload <テーマID> --dir <dir>` |
| テーマ書き出しの静的ファイルのフォルダ | `mtb sites theme-export-settings get` / `update` |
| ブロックエディタのカスタムブロック | `mtb sites block-editor blocks list` / `get` / `create` / `update` / `delete` |
| Webサービスパスワードの発行 | `mtb users api-password issue` |
| サイトの Data API の許可 | `mtb sites data-api get` / `update` |
| アセットの中身の差し替え（ID と URL はそのまま） | `mtb sites assets replace` |
| アセットにできないファイル（.js .html）をサイトに置く | `mtb sites files upload` / `delete` |
| Data API の監査ログを見る | `mtb audit-logs list` / `get` |

生成コマンドと同じ組み立てなので `--set` `--fields` `--extract` `--dry-run`、
ファイルを送るコマンドでは `--dir`（ディレクトリを階層ごと送る）が効きます。

## 2つで1組

| | 入れる先 | 役割 |
| --- | --- | --- |
| [mt-plugin-mtb-pro](https://github.com/ideamans/mt-plugin-mtb-pro) | MT サーバ | エンドポイントを足す |
| この拡張 | mtb を使う手元 | コマンド・`mtb llm` の章・Claude Code のスキルを足す |

## 入れる

```bash
git clone git@github.com:ideamans/mtb-plugin-pro.git
mtb extensions install ./mtb-plugin-pro
mtb extensions check mtb-pro        # MT 側にプラグインが入っているか
```

作業の前に `export MTB_AUDIT_NOTE="何の作業か"` を入れておくと、全リクエストに説明が付いて
監査ログの `note` に残ります（`mtb audit-logs list --note …` で引けます）。

テーマとサイトのファイルを送るコマンドは、MT 側の `mt-config.cgi` に
`MtbProAllowFileUpload 1` が要ります（既定では無効）。

Claude Code には同梱のプラグイン（`plugins/mtb-pro`、スキル `mtb-pro`）を入れます。

```bash
claude --plugin-dir ./mtb-plugin-pro/plugins/mtb-pro   # 試すなら
```

## 中身

| ファイル | 役割 |
| --- | --- |
| `mtb-extension.json` | マニフェスト（名前・版・要る MT プラグインとエンドポイント ID） |
| `spec.json` | コマンドの定義（mtb の `internal/spec/spec.json` と同じ形） |
| `llm.md` | `mtb llm` の「拡張: mtb-pro」の章 |
| `plugins/mtb-pro/` | Claude Code のプラグイン |

## 開発

```bash
make validate                                               # mtb extensions validate .
MTB_EXTENSIONS_PATH=$PWD mtb themes files upload --help     # 入れずに試す
make install                                                # mtb extensions install . --force
```

## ライセンス

商用ライセンス（条件は別途）。mtb 本体は OSS です。
