## 何ができるか

標準の Data API に無く、管理画面でしかできなかった操作。

| やりたいこと | コマンド |
| --- | --- |
| 記事・ウェブページを別の人の名義にする | `sites entries author update` / `sites pages author update` |
| テーマを MT に入れる（ディレクトリごと） | `themes files upload <テーマID> --dir <ディレクトリ>` |
| テーマ書き出しの静的ファイルのフォルダを決める | `sites theme-export-settings update` |
| ブロックエディタのカスタムブロックを作る・直す | `sites block-editor blocks create / update / ...` |
| 作ったユーザーを Data API にサインインさせる | `users api-password issue`（既定で無効。下を参照）＋ `sites data-api update` |
| アセットの中身を、ID と URL を保ったまま差し替える | `sites assets replace` |
| .js や .html をサイトに置く（アセットにできないもの） | `sites files upload --dir` |
| Data API で何がされたかを見直す（監査） | `audit-logs list` / `audit-logs get` |
| 利用者を一括で登録・更新・削除する（行ごとの結果つき。MTA） | `users bulk import` / `users bulk export` |
| LDAP の設定を診断する・同期して何が変わったかを見る（MTA） | `directory get` / `directory synchronize` |
| いま何が使えるかを見る（入っているか・版・開け閉め・スイッチ・権限をまとめたカタログ） | `endpoint-policy get` |
| 別の MT（旧版のバックアップ）の差分を、ID・日時・作成者を保ったまま書き込む（移行） | `objects sync` ＋ `sites assets restore-file` |

## ライセンス（月額 $10・7日の試用）

拡張と MT プラグインは無料で配布しているが、**コマンドを使うにはライセンスが要る**。ライセンスは**ユーザー（メールアドレス）単位**で
1人月額 $10（税込み・日割り）。**サイト・MT・端末の数は数えない**（1人が20サイトに使っても $10、1つのサイトを2人で使えば $20）。
MT 側にライセンスキーは無い（確かめるのは手元の mtb だけ）。企業が従業員の分をまとめて払うこともある（その場合、従業員は `mtb pro activate` だけで有効になり、購入の手続きは要らない）。料金の詳細は https://www.mtbcli.com/pro/pricing

```bash
mtb pro status            # 状態（= mtb license status。--json）
mtb pro activate          # 有効にする（= mtb license activate。ブラウザでサインイン。試用・購入もその画面）
mtb version               # 「mtb Pro <版> — 有効」などの1行
```

- 無い・切れた・延長できないときは**送らずに終了コード 9**。**エラーの文が示す操作だけをする。**
  `mtb upgrade` と出たら mtb が古く、id.mtbcli.com の今の鍵を確かめられない（有効にし直しても直らない）。
  それ以外は**利用者に `mtb pro activate` を頼む**（ブラウザでのサインインが要る。エージェントが代わりに有効にしたり買ったりしない）。
  SSH の先では `--no-browser`（URL を手元のブラウザで開き、画面のトークンを貼り付ける）
- トークンは端末に縛られ、7日で自動延長する（ネットが要る。オフラインで期限切れだと 9）。CI は `MTB_LICENSE` に CI 用のトークン
- `--dry-run` はライセンスが無くても使える（何も送らない）

## ファイルを書く操作は既定で無効

`themes files upload` と `sites files upload / delete` は**サーバにファイルを書く**。
MT 側の「ファイルの書き込み」のスイッチが OFF だと **403**（`File upload is disabled`）。既定は OFF。
**勝手に有効にしようとしないこと**（Data API からは変えられない）。利用者に頼む。どちらもシステム管理者だけが使える。

スイッチは2段。**サーバの管理者が `mt-config.cgi`（か環境変数）に `MtbProAllowFileUpload` を書いていればその値で固定**
（管理画面では変えられない）。書いていなければ、システム管理者が管理画面（システム > プラグイン > MtbPro > 設定 の
「スイッチ」）で ON にする。どちらで決まっているかは `mtb endpoint-policy get` の `switches`（`forcedBy: config` なら
mt-config.cgi）。エラーの文面も、管理画面で変えられるか、サーバの管理者に頼むかを言い分ける

- 実行できる種類（.php .cgi .pl .sh など）と、`.` で始まるファイル（.htaccess）は
  設定に関係なく常に拒否される。**途中の拡張子も見る**（`x.php.txt` も 400。MtbPro 0.8.1〜）。
  `web.config`・`*.ini` も不可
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
- **テーマを上げ直しても、適用済みのサイトは変わらない。** サイトに効かせるには
  `sites themes apply` をやり直す。やり直すとテンプレートは**作り直されて ID が変わる**
  （テーマに無いテンプレートは消える）。テンプレートを ID で控えていたら引き直すこと
- テンプレートを名前で探さない。名前は MT の言語で訳される（Main Index → メインページ）。
  `sites templates list` の `templateType`（index など）か ID で引く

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

**`html` は生の HTML ではなく、ブロックの初期の中身をブロック記法で書く。**
外側の要素は `class_name` と `wrap_root_block` から MT が作る。

```bash
mtb sites block-editor blocks create 1 --set block.identifier=note --set block.label=注意書き \
  --set block.class_name=note \
  --set 'block.html=<!-- mt-beb --><p>ここに注意</p><!-- /mt-beb -->'
mtb sites block-editor blocks list 0          # サイト 0 は全体共通のブロック
```

記事の本文（`format: block_editor`）で使うときの種別は **`custom-<identifier>`**。中身も
ブロックとして入れ子にする（`<!-- mt-beb -->` だけのものは段落のブロック）。

```html
<!-- mt-beb --><p>はじめに</p><!-- /mt-beb -->
<!-- mt-beb t="custom-note" --><div class="note"><!-- mt-beb --><p>重要なお知らせです</p><!-- /mt-beb --></div><!-- /mt-beb -->
```

- 生の HTML を `html` に入れても保存も公開もできてしまう（エラーにならない）が、
  管理画面のエディタで開くと中身を編集できないブロックになる。上の形で書くこと
- `identifier` は**英数字と `_` だけ（ハイフン不可）**。違えば 400 で、使える候補を返す。
  ラベルも必須。**全体共通とサイトで重ねられない**（409）
- `update` は書いた項目だけを変える。**項目名の綴り違いは 400**（黙って捨てない）
- `wrap_root_block` は作成時に省くと true（管理画面の既定と同じ）

## 作ったユーザーを Data API で使えるようにする

Data API で作ったユーザーがサインインできない理由は3つ。全部 API で埋まる。

```bash
mtb users update 5 --user '{"systemPermissions":["sign_in_data_api"]}'   # ① 本体
mtb users api-password issue 5 --extract apiPassword                     # ② この拡張
mtb sites data-api update 1 --enabled true                               # ③ この拡張
```

- **② は既定で無効。** サーバの管理者が MT のプロセスに環境変数 `MTBPRO_ENABLE_API_PASSWORD_ISSUE=1` を
  渡したときだけ動く。無効なら 403 `Issuing Web Services Passwords is disabled`。**管理画面の設定・mt-config.cgi・
  `MtbProAllowAll` では開かない**（エージェントが開ける手段も無い）。`endpoint-policy get` の `apiPasswordIssue` と、
  `issue_api_password` の `blockedBy` に `env:MTBPRO_ENABLE_API_PASSWORD_ISSUE` が出る。無効なら、パスワードは
  管理画面（ユーザーの編集 → Webサービスパスワード）で利用者に発行してもらう
- **② は発行し直すと前の値が使えなくなる。** 値は応答で1度だけ返り、あとから
  取り出せない。控えるのは利用者の仕事（ログや会話に残さない）
- `me` で自分の分を発行できる。他人の分は、ユーザーのプロフィールを編集できる人（システム管理者か、
  システムの「ユーザーとグループの管理」= edit_other_profile を持つ人）。ただし**システム管理者と無効のユーザーの分は
  システム管理者だけ**（403 `Only a system administrator can issue ...`）
- **③ 新しいサイトは Data API が無効で始まる**（インストーラが作った最初のサイトも、
  `mtb sites create` で作ったサイトも）。システム管理者は素通りするので気づかない。
  一般ユーザーだけが理由の分からない **403 Forbidden** になる（中身の無い 403 は権限
  ではなくこれを疑う）。サイトを作ったら、一般ユーザーに使わせる前に `update` する。
  `get` で確かめられる

## アセットの差し替え

```bash
mtb sites assets replace 1 42 --file ./logo.png
```

- **ID・URL・ファイル名はそのまま**。記事やカスタムフィールドからの参照が切れない
  （本体の `--replace` は消して上げ直すので ID が変わる）
- 拡張子が変わる差し替えは 400（URL が .jpg のまま PNG を配ることになる）
- 送ったバイト列をそのまま置く。**MT がアップロード時に行う画像の処理
  （向きの補正など）はかからない**。サムネイルと寸法は新しいファイルに追随する
- 送ったファイルの名前は使われない（`logo-v2.png` を送ってもアセットは `logo.png` のまま）
- **URL が同じなので、ブラウザや CDN のキャッシュが古い中身を返すことがある。**
  すぐに見せたいなら、差し替えではなく新しいアセットにして参照を張り替える

## サイトのファイル（アセットにしない）

```bash
mtb sites files upload 1 --dir ./dist/js --path /js
mtb sites files delete 1 --path /js/old.js --yes
```

アセットにならないので、`mtb sites assets list` には出ない。MT が書き出したファイル
（index.html など）も上書き・削除できてしまうが、次の再構築で戻る。

- **アセットのファイルは上書きも削除もできない**（409。どのアセットかと、使うべき
  `sites assets replace` / `delete` を返す）。記録とファイルが食い違うのを防ぐため
- 消すのは**1ファイルずつ**。ディレクトリを指すと 400
- **サーバにあるファイルの一覧を取るコマンドは無い。** ハッシュ付きのビルド（`app.3f2a.js`）を
  上げ直すと古いファイルが残る。何を上げたかは監査ログで引ける:
  `mtb audit-logs list --endpoint upload_site_file --site-id 1 --status 200 --all --fields createdAt,files,params`
  （`params.path` と `files[].fileName`）。今回のビルドに無いものを `delete` する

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

- **`createdAt` は UTC**（`…Z`）。表示するときは現地の時刻に直す
- `--since` / `--until` に時差を付けなければ **MT のタイムゾーン（`DefaultTimezone`）**の
  時刻として読む。**日付だけの `--until` はその日の終わりまで**含む
  （`--since 2026-10-26 --until 2026-10-26` で、その日1日分）。どう読んだかは応答の
  `range`（UTC）に出るので、件数が思ったより少なければまずそこを見る
- `status: 0` は**完了しなかった操作**（途中で落ちた）。`--failed true` に含まれる
- 送った値の**秘密（password・token など）は `[redacted]`**。長い値は先頭だけで、長さと
  SHA-256 が付く。ファイルは名前・大きさ・SHA-256 だけ（中身は残らない）
- `result` は結果のリソース（`entry:42`）。作られた・変わったものをそこから辿る
- 監査ログを読んだ記録も残るが、一覧では既定で除く（`--include-audit-reads true` で出る）
- 読み取りは既定で残らないが、`users bulk export`（`GET /users/bulk`）と `directory` の診断は常に残る（MtbPro 0.8.1〜）
- `note` が `audit write failed: …` の行は、全部の項目では書けず最小限で残した行（パラメータ・User-Agent は無い）
- **監査ログを消すコマンドは無い**（作れない）。保持期間（既定 365 日）を過ぎたものだけが消える
- **残らないもの**: 存在しないエンドポイント、トークン無し、サイトの Data API が無効、で
  MT が先に断ったリクエスト。それは Web サーバのアクセスログにある（User-Agent が `mtb/<版>`）

## 利用者の一括処理と LDAP（Movable Type Advanced）

Movable Type Advanced（MTA）の Enterprise.pack の機能を、扱いにくいところを埋めて使う。
**Enterprise.pack が無い MT では 409**（`directory get` と `users bulk export` だけはどの MT でも動く）。
本体にも `users export / import / synchronize` と `groups synchronize` があるが、次の理由でこちらを使う。

| 本体の動き（MTA 9.3.0 で実測） | mtb-pro |
| --- | --- |
| `users export` の CSV は Shift_JIS（日本語の環境） | `users bulk export` は UTF-8（JSON の行か `--output csv`） |
| `users import` の register の行は13列ちょうどが要る（使うのは6列） | `users bulk import` は JSON の行か CSV を受け、列を補う |
| 取り込みの結果は「登録:n 人…」だけ | 行ごとの結果（`results`）。`--validate-only true` で書き込まずに確かめる |
| 同期は設定が足りなくても success を返し、グループの作成の失敗もログにだけ残る | `directory synchronize` は前後を比べて、変わったもの（変更前と後の値）と MT のログの警告・エラーを返し、何か失敗すれば `status: failed` |
| LDAP でないと同期はシステム管理者でも 403（権限の問題に見える） | 409 で「権限の問題ではない」と言う |

```bash
mtb directory get                                   # 何が使えるか・設定の落とし穴（checks の ok が false のもの）
mtb directory get --test true --extract test        # LDAP に実際につないで、利用者とグループを数える（何も変えない）

mtb users bulk export --output csv --extract csv --out users.csv   # UTF-8 の CSV（そのまま取り込みに戻せる）
mtb users bulk import --users @rows.json --validate-only true      # まず確かめる（書き込まない）
mtb users bulk import --users @rows.json                           # 行ごとの結果（status が failed なら results を読む）
mtb users bulk import --file users.csv                             # CSV（文字コードは推定。書き出しの見出しの行は飛ばす）

mtb directory synchronize                           # 利用者とグループ（ExternalGroupManagement が有効なら）
mtb directory synchronize --groups false            # 利用者だけ
```

行の形（`--users` の JSON）:

```json
[
  {"command": "register", "name": "hanako", "displayName": "山田 花子", "email": "hanako@example.com", "language": "ja", "password": "初期パスワード"},
  {"command": "update", "name": "taro", "newName": "taro2", "displayName": "鈴木 太郎", "email": "taro@example.com", "language": "ja"},
  {"command": "delete", "name": "old_user"}
]
```

- **`delete` の行は利用者を消す。** mtb は確認を挟まない（POST なので）。消す行があるときは、利用者に一覧を見せて了承を取ってから流す
- 取り込んだ利用者には、管理画面と Data API にサインインする権限が付く。サイトのロールは別に付ける（`mtb sites permissions grant`）
- 初期パスワードは MT 認証のときだけ要る。監査ログには残らない（伏せる）。応答にも出ない
- **外部ユーザー管理（LDAP）のときは取り込めない**（409。MT が断る）。利用者は LDAP から同期で入る
- `directory get` の `checks` で `ok: false` のものが、同期が黙って失敗する原因になる:

| check | 外れていると |
| --- | --- |
| `administrators_linked` | 管理者が LDAP のエントリに結びついていない。利用者の同期が「管理者が全員無効になる」で止まる（mtb-pro は 409） |
| `user_sync_attributes` | `LDAPUserSyncAttributes` が空。同期は成功しても表示名もメールも変わらない |
| `group_filter` | `LDAPGroupFilter` が空。グループの検索が OU 自身も拾い、作成に失敗する（本体は success を返す） |
| `group_members` | `LDAPUserGroupMemberAttribute` が空。グループは入るがメンバーが入らない |

これらは `mt-config.cgi` の設定で、API からは変えられない。利用者（サーバの管理者）に伝える。
**LDAP の利用者は、MT に一度サインインするまで MT の利用者にならない**（同期は MT にいる利用者を更新するだけ）。
グループのメンバーも、MT にいる利用者だけが入る。OpenLDAP の `groupOfNames`（member に DN）は、MT がメンバーを
`distinguishedName`（Active Directory の属性）で探すので結べない。`posixGroup`（memberUid）と
`LDAPUserGroupMemberAttribute uid` の組み合わせにする。

## 移行: ID と日時を保ったまま書き込む（objects sync）

ID ごと写した本番に、写した後に旧環境で編集された分を足す、という移行のための口。管理画面の取り込み（復元）は
ID をすべて振り直し、Data API は ID も作成日・更新日も指定できないので、ほかの手段では書けない。

- **既定で無効。** 「移行の書き込み」のスイッチが OFF だと 403（`Object sync is disabled`）。アセットのファイルを置く
  `sites assets restore-file` は「ファイルの書き込み」のスイッチも要る。どちらもシステム管理者だけ。**勝手に有効にしない**。
  スイッチの決まり方はファイルの書き込みと同じ2段（`MtbProAllowObjectSync` を mt-config.cgi に書けば固定、無ければ管理画面）
- **本体の保存の経路を通らない。** 再構築・公開キュー・リビジョン・保存時のコールバックが走らない（移行の途中で
  公開や外部への同期を走らせないため）。**書き終えたら再構築は別にする**。公開中の記事の HTML は古いまま残る
- **`--commit true` を付けないと書かない（下見）。** 必ず下見の結果を読んでから書く。何度流しても同じ結果になる
  （同じものは書かない・違う項目だけ書く）。**消すことはしない**

```bash
mtb objects sync --objects @objects.json --since 20260331143934                 # 下見
mtb objects sync --objects @objects.json --since 20260331143934 --commit true   # 書く
mtb sites assets restore-file 1 9001 --file ./9001-photo.jpg --sha256 <sha256>  # fileNeeded のアセットに
```

1件は `{type, id, values, tags, categories, assets, file}`。`type` と `values` は **MT のバックアップ（XML）の
要素名と列名そのまま**（`entry` `page` `category` `folder` `image` `file` `template` `templatemap` `field`、
カスタムフィールドは `field.<basename>`）。バックアップの属性と子要素を `values` に入れればよい。
`categories` は `[{id, primary}]`（記事の所属）、`assets` は `[{id, embedded}]`、`tags` は名前の配列。
**持たせなかった関係は触らない**（`tags` を省くとタグは変えない。`[]` なら外す）。

| state | 意味 | 既定の action |
| --- | --- | --- |
| `same` | 同じ（改行・制御文字・連続する空白の違いは同じとみなす。XML が制御文字を落とすため） | none |
| `create` | 無い。その ID で作る | create |
| `update` | 違い、この MT では `--since` の後に変わっていない | update（違う列だけ。更新日時も送った値） |
| `targetChanged` | この MT で `--since` の後に変わった | skip（`--prefer source` か `--force type:id` で書く） |
| `bothChanged` | 両方で `--since` の後に変わった | skip（同上） |
| `unknown` | 日時を持たない種類（アーカイブマッピング・フィールド定義）で違う | skip（同上） |
| `idCollision` | この MT で `--since` の後に作られた**別物**が同じ ID を使っている | skip（**何をしても書かない**。片付けは人が決める） |
| `error` | 書けない（親のサイト・カテゴリ・アセット・ユーザーが無いなど）。`error` に理由 | none |

- 判定は「この MT の更新日時が `--since` より後で、送った更新日時とも、**この口で前に書いた更新日時とも**違うか」。
  書いたときの更新日時は MT 側が覚えている（`mt_plugindata` の `objsync:<種類>:<ID>`）。だから一度流した後に source が
  また変わっても（切り替えの日に差分を流し直す）`update` になり、書いた後にこの MT で編集されたものは守られる
- カスタムフィールド（`field.<basename>`）は**送らなければ空にする**（バックアップは空の値を書き出さないため）。
  一部のフィールドだけ直したいときも、そのオブジェクトのフィールドは全部送る
- `--force` の `type` は送った `type`（ウェブページなら `page:123`、画像なら `image:45`）
- **参照の検査は書くとき（`--commit true`）だけ。** 下見では、同じ回で先に作るカテゴリ・アセットがまだ無いため。
  順番は **フィールド定義 → カテゴリ（親が先）→ アセット → 記事 → テンプレート → アーカイブマッピング**。
  親カテゴリが無いと MT は黙って親を 0 にする
- **ID が衝突したカテゴリ・アセットを指す記事は送らない。** 送ると、この MT の別物に付く（本文の `mt:asset-id` も）
- アセットに `file: {sha256}` を付けると、この MT のファイルと比べて `file`（same / missing / differs）と
  `fileNeeded` を返す。ファイルは `sites assets restore-file` で置く（記録は保存しない。`replace` と違い、
  ファイルがまだ無くても置ける。同じファイルは書き直さない）
- 作成者は ID のまま（`author_id`）。ユーザーは作らない（無い ID はエラー）
- 移行が終わったら、移行のスイッチを OFF にしてもらい、プラグインの設定でこの段（`migration`）を閉じてもらう

## 作成者の変更

- `--author-name`（サインイン名）か `--author-id` の**どちらか一方**。環境をまたぐなら名前
- 呼ぶ人は「すべての記事の編集」（ページは「ウェブページの管理」）。新しい作成者にも
  そのサイトの権限が要る（無ければ 400 `cannot be the author`）
- 同じ作成者なら何もしない。システムログに変更が残る

## 閉じられたエンドポイント（既定は閉じている）

**MtbPro 0.6 からは、入れただけでは何も使えない**（安全側。監査ログと `endpoint-policy get` だけは常に開いている）。
開けるのは3通り:

- **`MtbProAllowAll 1`**（mt-config.cgi か環境変数 `MT_CONFIG_MTBPROALLOWALL=1`）: すべてを開く。**AI でのテスト用**。
  mt-launcher のインスタンスは既定でこれを付けて起動する（`MTBPRO_ALLOW_ALL=0 ./launcher up <名前>` で外せる）
- 個別のスイッチ（mt-config.cgi）
- MT の管理画面（システム > プラグイン > MtbPro > 設定）で、使う機能だけ開ける

`mtb endpoint-policy get` の `allowAll` が true なら全部開いている。

### 作業の前に、何が使えるかをカタログで見る（0.7〜）

`endpoint-policy get` は**いま呼んだ人が何を使えるかのカタログ**。作業を始める前に1回読み、使えないものは使わずに
理由を利用者に伝える（試して 403 をもらってから考えない）。

```bash
mtb endpoint-policy get --extract version                         # 入っている MtbPro の版（404 なら MtbPro が入っていない）
mtb endpoint-policy get --extract usableCount                     # いま使える本数
mtb endpoint-policy get | jq '.items[] | select(.usable == false) | {id, blockedBy}'    # 使えないものと理由
```

- `items[].usable` は**すべての条件を合わせた結果**（プラグイン設定の開け閉め・使えるユーザーの名簿・システム管理者か・
  スイッチ・Enterprise.pack・LDAP）。`allowed` はプラグイン設定の開け閉め**だけ**なので、判断には `usable` を使う
- `blockedBy` は断られる理由を**すべて**、断られる順に並べたもの。最初のものが実際に返るエラー

  | blockedBy | 意味 | 誰が直すか |
  | --- | --- | --- |
  | `setting` | プラグインの設定で閉じている | MT の管理者（管理画面） |
  | `user` | 使えるユーザーの名簿に無い | MT の管理者（管理画面）。**別のプロファイルに替えて回避しない** |
  | `superuser` | システム管理者だけが使える | 利用者（システム管理者のプロファイルを使うか、頼む） |
  | `switch:file_upload` / `switch:object_sync` | スイッチが OFF | サーバの管理者か MT の管理者（`switches` の `forcedBy` で分かる） |
  | `enterprise` | Enterprise.pack が無い（Movable Type Advanced ではない） | 直せない。使わない |
  | `ldap` | LDAP の同期の設定が無い（`AuthenticationModule LDAP`・`ExternalUserManagement 1`） | サーバの管理者 |
  | `env:MTBPRO_ENABLE_API_PASSWORD_ISSUE` | Webサービスパスワードの発行が無効（既定）。MT のプロセスの環境変数 `MTBPRO_ENABLE_API_PASSWORD_ISSUE=1` でだけ開く | サーバの管理者。無効なら管理画面で発行してもらう |

- `requires` の `sitePermission` は**サイトごとの権限**（記事の編集・アセットの編集・カスタムブロック・テーマの書き出し）。
  サイトで違うのでここでは判断せず、`usable: true` でも呼んだときに 403 になりうる（システム管理者なら常に満たす）
- `you` は呼んだ人（`name`・`superuser`）、`enterprise` と `ldapSync` は MT の構成。0.6 以前の MtbPro は `version` と
  `usable` を返さない（`requires.mtPlugin.version` に満たないので `mtb extensions check mtb-pro` が知らせる）

- 閉じたものを呼ぶと **403 `turned off in the MtbPro plugin settings`**。権限の問題ではないので、
  プロファイルやロールを変えても通らない。開けるかどうかは利用者（MT の管理者）が決めること
- **Data API から開ける口は無い**（わざと）。エージェントが自分で開けようとしない
- 作業の前に `mtb endpoint-policy get` で、使うものが開いているかを見ておくとよい。
  サインインしていれば誰でも読める
- **使えるユーザーを絞れる**（構築者だけ）。名簿に無いと、システム管理者でも 403 `MtbPro is limited to the users listed`。
  `endpoint-policy get` の `usersRestricted` と `youAreAllowed` で分かる（名簿は出ない）

```bash
mtb endpoint-policy get --extract restricted                      # true なら運用時（選んだものだけ）
mtb endpoint-policy get                                           # items の allowed が false のものが閉じている
```

段（`group`）は危なさの順に5つ。既定はどれも閉じている。運用時のおすすめは「読み取り」と「コンテンツ」だけを開けること。

| group | エンドポイント |
| --- | --- |
| `read` 読み取り | テーマ書き出し設定・カスタムブロックを読む、サイトの Data API の許可を読む、`directory get` |
| `content` コンテンツの編集 | 作成者の変更、アセットの差し替え、カスタムブロックの作成・変更・削除、テーマ書き出し設定の変更 |
| `files` サーバのファイル | テーマ・サイトのファイルの書き込みと削除（ファイルの書き込みのスイッチも要る） |
| `access` 権限と利用者 | Webサービスパスワードの発行、サイトの Data API の許可、利用者の一括の書き出し・取り込み、LDAP の同期 |
| `migration` 移行 | `objects sync`・`sites assets restore-file`（移行のスイッチも要る。移行が終わったら閉じる） |
| `always` 閉じられない | 監査ログ（`audit-logs`）と `endpoint-policy get` |

一度絞ると、MtbPro の版を上げて増えたエンドポイントは**閉じたまま**になる（管理画面で開ける）。
絞れるのは MtbPro のエンドポイントだけで、MT 本体の Data API は MT のロールで絞る。
閉じたものへの呼び出しも監査ログに 403 で残る。

## 失敗したとき

| 症状 | 原因 |
| --- | --- |
| 404 `Unknown endpoint` | MT 側に MtbPro が無い。`mtb extensions check mtb-pro` |
| 404 そのほか（`File not found` など） | 対象が無い。ID・パス・サイトを確かめる（プラグインはある） |
| 403 `File upload is disabled` | スイッチが OFF。文面が `admin screen` なら管理画面で ON にしてもらう、`mt-config.cgi … turns it off` ならサーバの管理者の判断（管理画面では変えられない）。どちらも利用者に伝える |
| 500 `Table '…mt_mtbpro_audit' doesn't exist`（監査ログ） | MtbPro を置いたあと、MT のアップグレードをしていない。管理画面を開くとアップグレードの画面が出るので、システム管理者に実行してもらう（人の作業）。それまでの書き込みは監査ログに残っていない |
| 403 `Only a system administrator` | システム管理者のプロファイルで |
| 403 `Issuing Web Services Passwords is disabled` | Webサービスパスワードの発行は既定で無効。サーバの管理者が環境変数 `MTBPRO_ENABLE_API_PASSWORD_ISSUE=1` を渡すまで使えない。利用者に伝え、管理画面で発行してもらう |
| 400 `Unknown parameter for …` / `must be numeric IDs`（テーマ書き出し設定） | `settings` のパラメータ名はエクスポーターが持つものだけ（`get` の `exporters[].params`）、値は文字列か文字列の配列、`*_ids` は数字だけ |
| 403 `Object sync is disabled` | 移行のスイッチが OFF。移行のあいだだけ ON にしてもらう（管理画面か mt-config.cgi。文面で分かる） |
| `objects sync` の `idCollision` | この MT で後から作られた別物と ID が重なっている。書けない。どちらを残すか利用者が決める |
| `objects sync` の `error` `does not exist on the target` | 指す先（サイト・カテゴリ・アセット・ユーザー）が無い。先にそれを送ったか、衝突していないかを見る |
| 403 `MtbPro is limited to the users listed` | 使えるユーザーが管理画面で絞られていて、このプロファイルのユーザーは名簿に無い。**別のプロファイルに持ち替えて回避しない**。利用者に伝える |
| 403 `turned off in the MtbPro plugin settings` | 運用時に閉じられている（上の「運用時に閉じられたエンドポイント」）。利用者に伝える。権限の問題ではない |
| 403 `Forbidden`（文面なし） | そのサイトの Data API が無効（上の ③） |
| 400 `This type of file is not allowed` | 拡張子。サイトのファイルは許可リスト、実行形式は常に不可 |
| 409 `already exists` | `--overwrite false` を付けた／ブロックの identifier の重複 |
| 409 `belongs to asset ID` | アセットのファイル。`sites assets replace` / `delete` で |
| 400 `Invalid "identifier"` | ブロックの identifier は英数字と `_` だけ（候補が返る） |
| `audit-logs` が 403 | 監査ログはシステム管理者だけ |
| 監査ログに `status: 0` が多い | 操作が途中で落ちている。MT のログ（システム）を見る |
| 500 `The audit log could not be written, so this endpoint … is refused` | 監査ログのテーブルに書けないので、危ない段（ファイル・アクセス権と利用者・移行）を MtbPro が断った（0.8.1〜）。**再試行で回避しない**。利用者に伝え、サーバの管理者に DB とシステムログを見てもらう |
