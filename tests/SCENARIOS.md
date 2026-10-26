# 実地テストのシナリオ

本物の MT（MT 9.0.9 / AWS の AMI。MtbPro と mtb-pro を入れた状態）で、
**エージェントが MT のサイトを組み立てるときの使い方**をなぞって確かめた記録。
単体テスト（MtbPro の `t/`）と dry-run・契約テスト（このディレクトリ）では、
「API はこう動く」という想定そのものの誤りを見つけられないため。

- 実施: 2026-10-26（MtbPro 0.1.0 / mtb-pro 0.1.0）
- 各シナリオは `MTB_AUDIT_NOTE="UCn …"` を付けて流し、最後に監査ログで全操作を引き直した
- 回帰は `tests/e2e.sh` に入れてある（下の「見つかったこと」のうち、挙動を直したものすべて）

## シナリオ

| | ユースケース | 使う機能 | 結果 |
| --- | --- | --- | --- |
| UC1 | Git で持っているテーマから新しいサイトを立ち上げ、別のサイトに複製する | `themes files upload --dir` → `sites themes apply` → `theme-export-settings update` → `export-theme` → 別サイトに apply | 期待どおり（F1・F2・F3） |
| UC2 | 編集部のアカウントを API で作り、mtb でサインインさせる | `users create` → `sign_in_data_api` → `users api-password issue` → `sites data-api update` → `auth login` | サイトの Data API を許可して通った（F5） |
| UC3 | 代理投稿と、作成者の付け替え（移行） | `sites entries author update`（名前で）・権限の無い人・権限の無い新作成者 | 期待どおり。再構築でページの作成者も変わる。403 / 400 の文面も妥当 |
| UC4 | ブロックエディタのカスタムブロックを作り、記事で使い、テーマで運ぶ | `sites block-editor blocks create / update` → `format: block_editor` の記事 → テーマ書き出しで別サイトへ | 動くが**例の書き方が誤り**だった（F7） |
| UC5 | ロゴを差し替える（記事からの参照を切らない） | `sites assets replace` | ID・URL・ファイル名を保ち、寸法と配信される中身が変わる。リンクも保たれる |
| UC6 | フロントエンドのビルド（ハッシュ付きの JS/CSS）を置き、上げ直し、古いものを消す | `sites files upload --dir` → 上げ直し → `sites files delete` | 置く・上げ直すは期待どおり。消す側に穴（F8・F9・F10） |
| UC7 | 今日の作業を監査ログでふり返る（失敗・誰が・何を送ったか） | `audit-logs list --note / --failed / --since`、`get`、伏せ字、SHA-256 | **「今日」が0件**（F12）。伏せ字と SHA-256 は手元と一致 |
| UC8 | エージェントが受けるエラーで次の手が分かるか | 上の全シナリオの失敗 | 403・404 の助言が状況と合っていなかった（F6・F11） |
| UC9 | 拡張を入れずに MtbPro のエンドポイントを使う | `endpoints list` → `call --describe` → `call`（--file・--query・--yes） | 期待どおり（18 本すべて見える。誤った ID には候補、足りないパス値は名前で示す） |
| UC10 | ウェブページの名義変更と、不要になったブロックの片付け | `sites pages author update`、`blocks create / delete` | 名義は期待どおり。ブロックの作成で意味の読めないエラー（F14・F15） |

## 見つかったこと

**F 番号のうち太字は挙動を直したもの**（MtbPro か mtb 本体）。ほかは説明の誤り・不足で、
llm.md・SKILL.md・本体の 00-guide とスキルを直した。

| | 見つかったこと | 直したところ |
| --- | --- | --- |
| F1 | テンプレートの名前は MT の言語で訳される（`Main Index` → メインページ）。名前で探すと見つからない。Data API のテンプレートには identifier も無い | `templateType` か ID で引く、と各所に |
| F2 | テーマを上げ直しても適用済みのサイトは変わらない。当て直すとテンプレートが作り直されて ID が変わる | llm.md・00-guide・mtb-theme |
| F3 | 本体の `export-theme --include` の注記が「API では設定できない」で終わっていた | mtb-pro での設定方法を添えた（生成物の注記） |
| F4 | `extensions install` が拡張の tests/ も写す | 読み込まれないので害は無い。直さない |
| F5 | **API で作ったサイトも** Data API が無効で始まる（「インストーラの最初のサイトだけ」と書いていた） | llm.md・SKILL.md・00-guide・mt-cms-design・MtbPro の README |
| **F6** | 中身の無い `403 Forbidden`（サイトの Data API が無効）にも「ロールを確認」と助言していた。`Only a system administrator` も同じ | 本体の助言を MT の文面で出し分けた |
| F7 | カスタムブロックの `html` を生の HTML で例示していた。保存も公開もできるが、管理画面のエディタでは中身を編集できないブロックになる。正しくはブロック記法で、外側の要素は `class_name` と `wrap_root_block` から作られる。記事では `custom-<identifier>` の中にブロックを入れ子にする | llm.md・SKILL.md・dry-run の例・OpenAPI の説明 |
| **F8** | サイトのファイルの削除でディレクトリを指すと「`js` という種類のファイルは許可されていない」と返っていた | ディレクトリは先に断り、そう言う |
| **F9** | サイトのファイルの口で、**アセットのファイル**を上書き・削除できた（寸法の記録が食い違う／ファイルの無いアセットが残る） | 409 で断り、どのアセットか・使うべきコマンドを返す |
| F10 | サーバにあるサイトのファイルを一覧する口が無い。ハッシュ付きのビルドを上げ直すと古いファイルが残る | 監査ログ（`upload_site_file` の `files` と `params.path`）で引く手順を書いた。一覧の口は今後の候補 |
| **F11** | 拡張のコマンドのあらゆる 404 に「MT にプラグインが無いかも」と添えていた（`File not found` にも） | `Unknown endpoint` のときだけ添える。本体の 404 の助言も同じく出し分けた |
| **F12** | 監査ログの `--since 2026-10-26` が UTC として読まれ、日本時間の午前の操作が前日に落ちて**今日の分が0件**。日付だけの `--until` もその日の 0 時で切れていた | 時差の無い指定は MT の `DefaultTimezone` で読み、日付だけの `until` はその日の終わりまで。使った範囲を `range` で返す |
| **F13** | 本体の `--fields` と `--all` が、一覧の `items` と `totalResults` 以外の上位のキー（F12 の `range`）を落としていた | 残すようにした |
| **F14** | カスタムブロックの identifier にハイフンを入れると `409 Saving block failed: Invalid value`。ラベルが空でもアイコンが大きすぎても同じ文 | 先に検証して 400 で理由と候補（`tmp-banner` → `tmp_banner`）を返す |
| **F15** | ラベルの無いカスタムブロックを作ると 500（MTBlockEditor の `new_from_json` の中で落ちる） | F14 の検証で先に 400 にする |

## 見たが問題なかったこと

- 作成者の変更は再構築で個別ページとインデックスに反映される。権限の無い人は 403、
  そのサイトに権限の無い新作成者は 400（`cannot be the author`）、ロールを付ければ通る
- アセットの差し替えは送ったファイル名を使わない（`logo-v2.png` を送っても `logo.png`）。
  URL が変わらないので、ブラウザや CDN のキャッシュが古い中身を返すことはある（説明に書いた）
- 実行形式（.php）・ドットファイル（.htaccess）・`..`・許可リスト外（.zip）・システム管理者でない人は、
  それぞれ理由の分かる文で断られる。削除は `--yes` が無ければ送らない
- 監査ログ: パスワードは `[redacted]`、Webサービスパスワードの発行結果は残らない、
  アップロードしたファイルの SHA-256 は手元の `shasum -a 256` と一致、作業の説明（`note`）で引ける
- `mtb call`: 拡張が無くても 18 本すべてを `endpoints list` で見つけ、`--describe` で
  パラメータを読み、呼べる。監査ログにも `note` 付きで残る

## 管理画面で目で見てほしいもの

ブラウザでのサインイン（パスワードの入力）はしていないので、管理画面のブロックエディタでの
見え方は確かめていない。サーバ側のパーサ（`MT::BlockEditor::Parser`）で、F7 の正しい形が
「カスタムブロックの中に段落ブロック」として読まれることまでは確かめた。

## Movable Type Advanced（2026-10-26・MtbPro 0.2.0 / mtb-pro 0.2.0）

MTA 9.3.0 の配布 zip を `../mt-launcher` で手元に立て（MT 認証と、OpenLDAP をつないだ LDAP 認証の2つ）、
本体の Enterprise.pack のエンドポイントを先に試してから、扱いにくいところを mtb-pro に足した。回帰は `tests/e2e-mta.sh`。

| | ユースケース | 本体の動き | mtb-pro |
| --- | --- | --- | --- |
| UC11 | 利用者を CSV で書き出して直し、取り込み直す | 書き出しは Shift_JIS。取り込みの register は13列ちょうど（使うのは6列）。結果は人数の文だけ | `users bulk export`（UTF-8）・`users bulk import`（列を補い、行ごとの結果・`--validate-only`） |
| UC12 | LDAP で名前やメールが変わった人を MT に反映する | `LDAPUserSyncAttributes` が無いと success で何も変えない。管理者が LDAP に結びついていないと 403 | `directory get` が先に知らせ、`directory synchronize` が変更前と後の値を返す |
| UC13 | LDAP のグループを MT に入れる | `LDAPGroupFilter` が無いと OU 自身を拾って作成に失敗し、それでも success。メンバーは `LDAPUserGroupMemberAttribute` が無いと入らない（ログに警告だけ） | 同期の `logs` にログの警告・エラーを出し、失敗なら `status: failed` |
| UC14 | MT 認証のまま同期を呼ぶ | システム管理者でも 403（ロールの問題に見える） | 409 で「権限の問題ではない」 |

見つかったこと（MtbPro 側で直したもの）:

- **設定値を関数の引数に並べるときの空リスト。** `$cfg->LDAPGroupFilter` が未設定だと空リストになり、診断の
  `_check` の引数がずれて「設定されている」と出た。`scalar` で読む（CLAUDE.md の罠そのもの）
- 利用者の作成で入れ子の JSON に入ったパスワード（`user={"password":…}`、一括の行）が、監査ログに平文で残っていた
  （セキュリティの点検の 1 番）。JSON の値の中のキーも伏せるようにした。`authorization` とクエリ文字列も伏せる
- OpenLDAP の `groupOfNames` ではメンバーを結べない（MT は DN を `distinguishedName` で探す）。`posixGroup` にした
