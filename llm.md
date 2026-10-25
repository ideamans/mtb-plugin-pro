## 何ができるか

標準の Data API に無く、管理画面でしかできなかった操作。

| やりたいこと | コマンド |
| --- | --- |
| 記事・ウェブページを別の人の名義にする | `sites entries author update` / `sites pages author update` |
| テーマを MT に入れる（ディレクトリごと） | `themes files upload <テーマID> --dir <ディレクトリ>` |
| テーマ書き出しの静的ファイルのフォルダを決める | `sites theme-export-settings update` |
| ブロックエディタのカスタムブロックを作る・直す | `sites block-editor blocks create / update / ...` |
| 作ったユーザーを Data API にサインインさせる | `users api-password issue` ＋ `sites data-api update` |
| アセットの中身を、ID と URL を保ったまま差し替える | `sites assets replace` |
| .js や .html をサイトに置く（アセットにできないもの） | `sites files upload --dir` |
| Data API で何がされたかを見直す（監査） | `audit-logs list` / `audit-logs get` |

## ファイルを書く操作は既定で無効

`themes files upload` と `sites files upload / delete` は**サーバにファイルを書く**。
MT 側の `mt-config.cgi` に `MtbProAllowFileUpload 1` が無いと **403**
（`File upload is disabled`）。**勝手に有効にしようとしないこと**。サーバの設定なので
利用者に頼む。どちらもシステム管理者だけが使える。

- 実行できる種類（.php .cgi .pl .sh など）と、`.` で始まるファイル（.htaccess）は
  設定に関係なく常に拒否される
- サイトのファイルの拡張子は `MtbProFileExtensions` の許可リストに限る
  （既定: js css html json svg 画像 フォント など）。足りなければ利用者に頼む
- `path` に `..` は使えない。**`--overwrite` の既定は true**（同名を上書き。
  `--dir` のやり直しを安全にするため）。上書きしたくなければ `--overwrite false`（409 になる）

## テーマを入れる

```bash
mtb themes files upload my-theme --dir ./themes/my-theme   # theme.yaml を含むディレクトリ
mtb themes get my-theme --fields id,name,version            # 見えれば入っている
mtb sites themes apply 1 my-theme --confirm "<サイト名>" --yes
```

- **テーマ ID はディレクトリ名**。`theme.yaml` の `id` と同じにする
- 置き場所は MT の `ThemesDirectory`（AWS の AMI なら `/data/file/themes`）。
  同じ ID が既にあればそこを上書きする
- 静的ファイルは `blog_static/` の下に置く（mtb-theme スキルの罠と同じ）
- テーマを消すのは本体の `mtb themes delete`（ディレクトリごと消える）

## テーマ書き出しの設定

**テーマを適用すると、書き出しの設定は消える。** 書き出す直前に設定すること。
設定しないまま `sites export-theme` すると、success なのに静的ファイルの無いテーマになる。

```bash
mtb sites theme-export-settings update 1 --static-directories '["css","js","images"]'
mtb sites export-theme 1 ...
```

`--static-directories` はサイトのパスの**直下のフォルダ名**の JSON 配列。
その他のエクスポーターの設定は `--settings`（`get` の `exporters` に一覧）。

## カスタムブロック

**本文は MT 自身のブロック書き出しと同じ形**（snake_case）。管理画面で書き出した
JSON を `--block @file.json` でそのまま入れられる。

```bash
mtb sites block-editor blocks create 1 --set block.identifier=note --set block.label=注意書き \
  --set 'block.html=<div class="note"><p>本文</p></div>'
mtb sites block-editor blocks list 0          # サイト 0 は全体共通のブロック
```

- `identifier` は英数字と `_` だけ。**全体共通とサイトで重ねられない**（409）
- `update` は書いた項目だけを変える。**項目名の綴り違いは 400**（黙って捨てない）
- `wrap_root_block` は作成時に省くと true（管理画面の既定と同じ）

## 作ったユーザーを Data API で使えるようにする

Data API で作ったユーザーがサインインできない理由は3つ。全部 API で埋まる。

```bash
mtb users update 5 --user '{"systemPermissions":["sign_in_data_api"]}'   # ① 本体
mtb users api-password issue 5 --extract apiPassword                     # ② この拡張
mtb sites data-api update 1 --enabled true                               # ③ この拡張
```

- **② は発行し直すと前の値が使えなくなる。** 値は応答で1度だけ返り、あとから
  取り出せない。控えるのは利用者の仕事（ログや会話に残さない）
- `me` で自分の分を発行できる。他人の分はシステム管理者（edit_other_profile）だけ
- **③ インストーラが作った最初のサイトは Data API が無効で始まる。** システム管理者は
  素通りするので気づかない。一般ユーザーだけが理由の分からない **403 Forbidden** になる
  （中身の無い 403 は権限ではなくこれを疑う）。`get` で確かめられる

## アセットの差し替え

```bash
mtb sites assets replace 1 42 --file ./logo.png
```

- **ID・URL・ファイル名はそのまま**。記事やカスタムフィールドからの参照が切れない
  （本体の `--replace` は消して上げ直すので ID が変わる）
- 拡張子が変わる差し替えは 400（URL が .jpg のまま PNG を配ることになる）
- 送ったバイト列をそのまま置く。**MT がアップロード時に行う画像の処理
  （向きの補正など）はかからない**。サムネイルと寸法は新しいファイルに追随する

## サイトのファイル（アセットにしない）

```bash
mtb sites files upload 1 --dir ./dist/js --path /js
mtb sites files delete 1 --path /js/old.js --yes
```

アセットにならないので、`mtb sites assets list` には出ない。MT が書き出したファイル
（index.html など）も上書き・削除できてしまうが、次の再構築で戻る。

## 監査ログ（Data API で何がされたか）

MtbPro は Data API の呼び出しを**全部**記録する（書き込みは既定で全部、読み取りは設定次第）。
誰が・いつ・どのエンドポイントを・何を送って・結果どうなったか。見られるのはシステム管理者だけ。

```bash
mtb audit-logs list --since 2026-10-01 --failed true              # 失敗した操作
mtb audit-logs list --user-name writer --all --fields createdAt,endpoint,path,status
mtb audit-logs list --endpoint delete_entry --since 2026-10-24T00:00:00+09:00
mtb audit-logs list --note 移行                                    # 作業の説明で引く
mtb audit-logs get 123                                             # 送ったパラメータまで
```

**作業を始める前に `MTB_AUDIT_NOTE` を入れること。** mtb は全リクエストに
`X-MTB-Audit-Note` ヘッダとして付けて送り、監査ログの `note` に残る。何十回と叩く作業でも、
あとで「どの依頼の操作か」を1語で引ける。

```bash
export MTB_AUDIT_NOTE="記事の移行（stg→本番、依頼: 2026-10-25）"
```

- **時刻は UTC**（`createdAt` は `…Z`）。`--since` に時差を付けなければ UTC として扱う。
  日本時間で絞るなら `+09:00` を付ける
- `status: 0` は**完了しなかった操作**（途中で落ちた）。`--failed true` に含まれる
- 送った値の**秘密（password・token など）は `[redacted]`**。長い値は先頭だけで、長さと
  SHA-256 が付く。ファイルは名前・大きさ・SHA-256 だけ（中身は残らない）
- `result` は結果のリソース（`entry:42`）。作られた・変わったものをそこから辿る
- 監査ログを読んだ記録も残るが、一覧では既定で除く（`--include-audit-reads true` で出る）
- **監査ログを消すコマンドは無い**（作れない）。保持期間（既定 365 日）を過ぎたものだけが消える
- **残らないもの**: 存在しないエンドポイント、トークン無し、サイトの Data API が無効、で
  MT が先に断ったリクエスト。それは Web サーバのアクセスログにある（User-Agent が `mtb/<版>`）

## 作成者の変更

- `--author-name`（サインイン名）か `--author-id` の**どちらか一方**。環境をまたぐなら名前
- 呼ぶ人は「すべての記事の編集」（ページは「ウェブページの管理」）。新しい作成者にも
  そのサイトの権限が要る（無ければ 400 `cannot be the author`）
- 同じ作成者なら何もしない。システムログに変更が残る

## 失敗したとき

| 症状 | 原因 |
| --- | --- |
| 404（パスは合っている） | MT 側に MtbPro が無い。`mtb extensions check mtb-pro` |
| 403 `File upload is disabled` | `MtbProAllowFileUpload 1` が無い。利用者に頼む |
| 403 `Only a system administrator` | システム管理者のプロファイルで |
| 403 `Forbidden`（文面なし） | そのサイトの Data API が無効（上の ③） |
| 400 `This type of file is not allowed` | 拡張子。サイトのファイルは許可リスト、実行形式は常に不可 |
| 409 `already exists` | `--overwrite false` を付けた／ブロックの identifier の重複 |
| `audit-logs` が 403 | 監査ログはシステム管理者だけ |
| 監査ログに `status: 0` が多い | 操作が途中で落ちている。MT のログ（システム）を見る |
