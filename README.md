# mtb-plugin-pro

[mtb](https://github.com/ideamans/mtb)（Movable Type Builder CLI）の拡張です。
MT プラグイン [MtbPro](https://github.com/ideamans/mt-plugin-mtb-pro) が足す
「管理画面でしかできなかった操作」のエンドポイントに、mtb のコマンドを生やします。

| やりたいこと | コマンド |
| --- | --- |
| 記事・ウェブページの作成者を変える | `mtb sites entries author update` / `mtb sites pages author update` |
| テーマを MT に入れる（ディレクトリごと） | `mtb themes files upload <テーマID> --dir <dir>` |
| テーマ書き出しの静的ファイルのフォルダ | `mtb sites theme-export-settings get` / `update` |
| ブロックエディタのカスタムブロック | `mtb sites block-editor blocks list` / `get` / `create` / `update` / `delete` |
| Webサービスパスワードの発行（既定で無効。MT のプロセスに環境変数 `MTBPRO_ENABLE_API_PASSWORD_ISSUE=1` が要る） | `mtb users api-password issue` |
| サイトの Data API の許可 | `mtb sites data-api get` / `update` |
| アセットの中身の差し替え（ID と URL はそのまま） | `mtb sites assets replace` |
| アセットにできないファイル（.js .html）をサイトに置く | `mtb sites files upload` / `delete` |
| Data API の監査ログを見る | `mtb audit-logs list` / `get` |
| 利用者の一括の取り込み・書き出し（行ごとの結果つき。Movable Type Advanced） | `mtb users bulk import` / `export` |
| LDAP の設定の診断と、変わったものを返す同期（Movable Type Advanced） | `mtb directory get` / `synchronize` |
| どのエンドポイントが開いているか（運用時は MT の管理画面で閉じられる） | `mtb endpoint-policy get` |

生成コマンドと同じ組み立てなので `--set` `--fields` `--extract` `--dry-run`、
ファイルを送るコマンドでは `--dir`（ディレクトリを階層ごと送る）が効きます。

## ライセンス

拡張と MT プラグインは無料で配布しています。**コマンドを使うにはライセンス（月額 $10 税込み・日割り）が要ります。**
初めてなら7日の試用ができます。ライセンスはユーザー（メールアドレス）ごとで、サイト・MT・端末の数は問いません（1人が複数のサイトに使っても $10、1つのサイトを2人で使えば $20）。企業が従業員の分をまとめて払うこともできます。詳しくは [料金](https://www.mtbcli.com/pro/pricing)。

```bash
mtb extensions install mtb-pro
mtb pro activate          # ブラウザで id.mtbcli.com にサインインし、この端末を有効にする（試用・購入もその画面で）
mtb pro status
mtb version               # mtb Pro <版> — 有効
```

ライセンスが無い・切れたときは、コマンドを送らずに終了コード 9 で止まります。確かめるのは手元だけです
（コマンドのたびにネットにはつながりません。トークンは7日で自動延長）。仕組みは mtb の README「有料の拡張のライセンス」。
`mtb pro` の別名と `mtb version` の1行は、マニフェストの `contributes` が足しています（mtb はこれを読む版が要ります）。

## 2つで1組

| | 入れる先 | 役割 |
| --- | --- | --- |
| [mt-plugin-mtb-pro](https://github.com/ideamans/mt-plugin-mtb-pro) | MT サーバ | エンドポイントを足す |
| この拡張 | mtb を使う手元 | コマンド・`mtb llm` の章・Claude Code のスキルを足す |

## 入れる

MT 側の MtbPro は [Releases](https://github.com/ideamans/mt-plugin-mtb-pro/releases) の zip を展開して MT の `plugins/` に置きます。

```bash
mtb extensions install mtb-pro      # 公式カタログから（mtb 0.4.0 以降）
mtb extensions check mtb-pro        # MT 側にプラグインが入っているか
```

作業の前に `export MTB_AUDIT_NOTE="何の作業か"` を入れておくと、全リクエストに説明が付いて
監査ログの `note` に残ります（`mtb audit-logs list --note …` で引けます）。

テーマとサイトのファイルを送るコマンドは、MT 側の `mt-config.cgi` に
ファイルの書き込みのスイッチが要ります（既定では無効。サーバの管理者が mt-config.cgi の `MtbProAllowFileUpload` で固定するか、無ければシステム管理者が管理画面で ON にする）。

運用に入ったら、MT の管理画面（システム > プラグイン > MtbPro > 設定）で危ないエンドポイントを
閉じられます。閉じたものは 403 で断られ、Data API から開ける口はありません。

Claude Code には同梱のプラグイン（`plugins/mtb-pro`、スキル `mtb-pro`）を入れます。mtb の公式のマーケットプレイス `mtbcli` にあります。

```
/plugin marketplace add ideamans/mtb-extensions
/plugin install mtb-pro@mtbcli
```

```bash
claude --plugin-dir ./mtb-plugin-pro/plugins/mtb-pro   # 手元で試すなら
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
MTB_EXTENSIONS_PATH=$PWD mtb themes files upload --help     # 入れずに試す
make test                                                   # 手元と CI で流すテスト一式
MTB_PROFILE=aws-test make e2e                               # 本物の MT に対して一通り（手動）
make install                                                # mtb extensions install . --force
```

## テスト

拡張はコードを持たないので、「宣言が正しいか」「送るものが正しいか」「MT プラグインと
食い違っていないか」「本物の MT で動くか」の4段で確かめます。

| | 何を見るか | どう流すか |
| --- | --- | --- |
| `make validate` | マニフェストと定義が読める・既存のコマンドとぶつからない・同梱の Claude Code のプラグインの版と書式 | `mtb extensions validate . --strict` |
| `make dry-run` | 全コマンドが送るメソッド・パス・パラメータ（`--dir` の階層の写し方も） | `tests/dry-run.txt` の期待値と `--dry-run` の出力を突き合わせる |
| `make contract` | MtbPro との約束（経路・メソッド・エンドポイント ID・OpenAPI 定義・**送るパラメータ名をプラグインが読んでいるか**・版） | 隣の `../mt-plugin-mtb-pro` を読む（`MT_PLUGIN_DIR` で場所を変えられる。無ければ飛ばす） |
| `make e2e` | 本物の MT に対して全機能を一通り（作ったものは片付ける） | `MTB_PROFILE` にシステム管理者のプロファイル。手動 |
| `make e2e-mta` | Movable Type Advanced が要るもの（利用者の一括処理・LDAP の同期） | `MTB_PROFILE` に MT 認証の MTA、`MTB_LDAP_PROFILE` に LDAP の MTA。手元の MTA は `../mt-launcher` で立てる（`./launcher up mta && ./launcher up mta-ldap --keep`）。手動 |

`make test` は前の3つ。CI も同じです（`.github/workflows/test.yml`）。CI は mtb 本体と
mt-plugin-mtb-pro を取ってくるので、両方を読めるトークンを secret `MTB_REPO_TOKEN` に置いてください。

期待値（`tests/dry-run.txt`）は、コマンドを足したら1件足し、定義を変えたら
`UPDATE=1 python3 tests/dry_run.py` で書き直して**差分を読んで**からコミットします。

## ライセンス

商用ライセンス（条件は別途）。mtb 本体は OSS です。
