#!/usr/bin/env bash
# 本物の MT に対して、拡張の全コマンドを一通り流す（手動。CI では流さない）。
#
# 前提: MT に MtbPro が入り、全部が開いていること。いちばん簡単なのは MT_CONFIG_MTBPROALLOWALL=1 で起動すること
#       （mt-launcher のインスタンスは既定でそうなる）。MtbPro は既定で閉じている（0.6〜）。
#       そうでなければ、管理画面で「すべて許可」・ファイルの書き込みのスイッチ ON（移行は移行のスイッチも。OFF なら断り方だけ確かめる）。
#       mtb のプロファイルはシステム管理者でサインイン済み。
#
#   MTB_PROFILE=aws-test make e2e
#   E2E_SITE=1               書き込むサイト（既定 1）
#   E2E_OTHER_USER_ID=2      Webサービスパスワードの再発行を試すユーザー（省くと飛ばす。
#                            自分の分を試すとプロファイルのパスワードが無効になるため）。
#                            発行は既定で無効なので、MT のプロセスに MTBPRO_ENABLE_API_PASSWORD_ISSUE=1 が要る
#
# 作ったもの（記事・テーマ・ブロック・アセット・ファイル）は名前に印を付け、最後に片付ける。
set -euo pipefail

MTB=${MTB:-mtb}
SITE=${E2E_SITE:-1}
TAG="mtbpro-e2e-$(date +%s)"
ROOT=$(cd "$(dirname "$0")/.." && pwd)
export MTB_EXTENSIONS_PATH=$ROOT
export MTB_AUDIT_NOTE="$TAG"
export MTB_LANG=en
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

pass=0
fail=0
ok() { pass=$((pass + 1)); echo "ok - $1"; }
ng() { fail=$((fail + 1)); echo "not ok - $1"; }
check() { # check <名前> <期待> <実際>
  if [ "$2" = "$3" ]; then ok "$1"; else ng "$1（want: $2 / got: $3）"; fi
}
refuses() { # refuses <名前> <エラーに含まれるべき文> <mtb の引数...>: 失敗し、その文を言うこと
  local name=$1 want=$2 out; shift 2
  if out=$(m "$@" 2>&1); then ng "$name（成功してしまった）"
  elif printf '%s' "$out" | grep -qF -- "$want"; then ok "$name"
  else ng "$name（want: $want / got: $out）"; fi
}
m() { "$MTB" "$@"; }

echo "# $TAG on $(m profile show 2>/dev/null | awk '/Base URL/{print $3}') site $SITE"

m extensions check mtb-pro >/dev/null && ok "MT 側に MtbPro のエンドポイントがそろっている" || ng "extensions check"

# --- 開いているエンドポイント（運用時の設定。開け閉めは管理画面でだけなので、ここでは読むだけ） ---
# 本数は拡張が要るエンドポイントの数（mtb-extension.json の requires.endpoints）と同じはず
want_endpoints=$(python3 -c 'import json,sys; print(len(json.load(open(sys.argv[1]))["requires"]["endpoints"]))' "$ROOT/mtb-extension.json")
check "開いているエンドポイントを読める（${want_endpoints}本）" "$want_endpoints" "$(m endpoint-policy get --extract totalResults)"
# カタログ（0.7〜）: 版・呼んだ人・使えるもの。usable: false のものは理由を必ず持つ
want_version=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["requires"]["mtPlugin"]["version"])' "$ROOT/mtb-extension.json")
check "カタログ: 入っている MtbPro の版" "$want_version" "$(m endpoint-policy get --extract version)"
check "カタログ: 呼んだ人はシステム管理者" true "$(m endpoint-policy get --extract you.superuser)"
check "カタログ: usable: false のものはどれも理由（blockedBy）を持つ" 0 \
  "$(m endpoint-policy get | python3 -c 'import json,sys; print(sum(1 for i in json.load(sys.stdin)["items"] if not i["usable"] and not i["blockedBy"]))')"
check "カタログ: 監査ログは使える" true "$(m endpoint-policy get | python3 -c 'import json,sys; print(str({i["id"]: i for i in json.load(sys.stdin)["items"]}["list_audit_logs"]["usable"]).lower())')"
if [ "$(m endpoint-policy get --extract restricted)" = true ]; then
  echo "# MtbPro は運用時の設定（選んだものだけ許可）になっている。閉じたものがあると以下は落ちる。管理画面で「すべて許可」に戻してから流す" >&2
fi

me=$(m users get me --extract name)
me_display=$(m users get me --extract displayName)

# --- 作成者 ---
entry=$(m sites entries create --site-id "$SITE" --set entry.title="$TAG" --set entry.status=Draft --extract id)
check "記事の作成者を名前で指定できる" "$me_display" "$(m sites entries author update "$SITE" "$entry" --author-name "$me" --extract author.displayName)"
check "変更は保存されている" "$me_display" "$(m sites entries get "$SITE" "$entry" --extract author.displayName)"
code=0; m sites entries author update "$SITE" "$entry" --author-name "no-such-user-$TAG" >/dev/null 2>&1 || code=$?
check "居ないユーザーは 404（終了コード 4）" 4 "$code"

# --- テーマ ---
mkdir -p "$WORK/theme/templates"
printf 'id: %s\nname: %s\nlabel: %s\nversion: 1.0\nclass: website\n' "$TAG" "$TAG" "$TAG" > "$WORK/theme/theme.yaml"
printf '<mt:WebsiteName>\n' > "$WORK/theme/templates/main_index.mtml"
m themes files upload "$TAG" --dir "$WORK/theme" >/dev/null
check "テーマをディレクトリごと入れると見える" "$TAG" "$(m themes get "$TAG" --extract id)"
m themes delete "$TAG" --yes >/dev/null && ok "テーマを消す"

# --- 書き出し設定 ---
m sites theme-export-settings update "$SITE" --static-directories '["css","js"]' >/dev/null
check "書き出しの静的フォルダ" 'css js' "$(m sites theme-export-settings get "$SITE" --extract staticDirectories | tr -d '[]",\n' | xargs)"

# --- カスタムブロック ---
ident="e2e_$(date +%s)"
beb='<!-- mt-beb --><p>e2e</p><!-- /mt-beb -->'   # html は生の HTML ではなくブロック記法
block=$(m sites block-editor blocks create "$SITE" --set block.identifier="$ident" --set block.label=E2E --set block.class_name=e2e --set "block.html=$beb" --extract id)
m sites block-editor blocks update "$SITE" "$block" --set block.label=E2E2 >/dev/null
check "カスタムブロックを部分更新" "E2E2 $beb" "$(m sites block-editor blocks get "$SITE" "$block" --extract label) $(m sites block-editor blocks get "$SITE" "$block" --extract html)"
refuses "identifier のハイフンは理由と候補つきで断る" "${ident}_x" \
  sites block-editor blocks create "$SITE" --set block.identifier="${ident}-x" --set block.label=E2E
m sites block-editor blocks delete "$SITE" "$block" --yes >/dev/null && ok "カスタムブロックを消す"

# --- Data API の許可 ---
# 元の設定を覚えておき、許可→確認→元に戻す（MT の初期値は「許可しない」のことがある）
dataapi_was=$(m sites data-api get "$SITE" --extract enabled)
m sites data-api update "$SITE" --enabled true >/dev/null
check "サイトの Data API を許可できる" true "$(m sites data-api get "$SITE" --extract enabled)"
m sites data-api update "$SITE" --enabled "$dataapi_was" >/dev/null
check "サイトの Data API を元に戻せる（$dataapi_was）" "$dataapi_was" "$(m sites data-api get "$SITE" --extract enabled)"

# --- Webサービスパスワード ---
if [ -n "${E2E_OTHER_USER_ID:-}" ]; then
  pw=$(m users api-password issue "$E2E_OTHER_USER_ID" --extract apiPassword)
  [ ${#pw} -ge 20 ] && ok "他のユーザーの Webサービスパスワードを発行" || ng "api-password issue"
else
  echo "skip - Webサービスパスワード（E2E_OTHER_USER_ID が無い）"
fi

# --- アセットの差し替え ---
python3 -I - "$WORK" <<'PY'
import struct, sys, zlib
def png(w, h, path):
    raw = b"".join(b"\0" + b"\xff\0\0" * w for _ in range(h))
    ch = lambda t, b: struct.pack(">I", len(b)) + t + b + struct.pack(">I", zlib.crc32(t + b) & 0xffffffff)
    open(path, "wb").write(b"\x89PNG\r\n\x1a\n" + ch(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + ch(b"IDAT", zlib.compress(raw)) + ch(b"IEND", b""))
png(2, 1, sys.argv[1] + "/small.png"); png(8, 6, sys.argv[1] + "/large.png")
PY
mv "$WORK/small.png" "$WORK/$TAG.png"
asset=$(m sites assets upload --site-id "$SITE" --file "$WORK/$TAG.png" --path "/$TAG" --extract id)
cp "$WORK/large.png" "$WORK/replace-$TAG.png"; mv "$WORK/replace-$TAG.png" "$WORK/$TAG.png"
m sites assets replace "$SITE" "$asset" --file "$WORK/$TAG.png" >/dev/null
check "アセットを差し替えると ID はそのまま寸法が変わる" "$asset 8" "$(m sites assets get "$SITE" "$asset" --extract id) $(m sites assets get "$SITE" "$asset" --extract meta.width)"
refuses "アセットのファイルはサイトのファイルとして消せない" "belongs to asset ID $asset" \
  sites files delete "$SITE" --path "/$TAG/$TAG.png" --yes
m sites assets delete "$SITE" "$asset" --yes >/dev/null && ok "アセットを消す"

# --- サイトのファイル ---
mkdir -p "$WORK/site"
printf 'console.log("%s");\n' "$TAG" > "$WORK/site/app.js"
url=$(m sites files upload "$SITE" --file "$WORK/site/app.js" --path "/$TAG" --extract url)
check "置いた .js が公開 URL で配信される" 200 "$(curl -s -o /dev/null -w '%{http_code}' "$url")"
refuses "ディレクトリは消さない" "points to a directory" sites files delete "$SITE" --path "/$TAG" --yes
m sites files delete "$SITE" --path "/$TAG/app.js" --yes >/dev/null
check "消すと 404" 404 "$(curl -s -o /dev/null -w '%{http_code}' "$url?$(date +%s)")"

# --- 移行: ID と日時を保ったまま書く（objects sync。移行のスイッチが要る） ---
# 写した時点（--since）は 2026-03-31。作る記事は写す前（03-01）に更新されたもの、という筋書き。
# update は「source では since の後に変わり、この MT では変わっていない」、targetChanged は
# 「source では変わっておらず、この MT で since の後に変わった」
author=$(m sites entries get "$SITE" "$entry" --extract author.id)
sid=$((900000 + $(date +%s) % 90000))
src() { # src <題> <更新日時>
  printf '[{"type":"entry","id":%s,"values":{"blog_id":%s,"author_id":%s,"status":1,"title":"%s","text":"body","created_on":"20200101000000","modified_on":"%s","authored_on":"20200101000000"},"tags":["%s"]}]' \
    "$sid" "$SITE" "$author" "$1" "$2" "$TAG"
}
if out=$(m objects sync --objects "$(src "$TAG sync" 20260301000000)" --since 20260331000000 --extract items.0.state 2>&1); then
  check "移行: 下見は作ると言うが書かない" "create" "$out"
  refuses "移行: 下見の後も記事は無い" "" sites entries get "$SITE" "$sid"
  check "移行: その ID で作る" "create" "$(m objects sync --objects "$(src "$TAG sync" 20260301000000)" --since 20260331000000 --commit true --extract items.0.state)"
  check "移行: もう一度流しても書かない（same）" "same" "$(m objects sync --objects "$(src "$TAG sync" 20260301000000)" --since 20260331000000 --commit true --extract items.0.state)"
  check "移行: ID・題・作成日時・更新日時を保つ" "$sid|$TAG sync|2020-01-01|2026-03-01" \
    "$(m sites entries get "$SITE" "$sid" --extract id)|$(m sites entries get "$SITE" "$sid" --extract title)|$(m sites entries get "$SITE" "$sid" --extract createdDate | cut -c1-10)|$(m sites entries get "$SITE" "$sid" --extract modifiedDate | cut -c1-10)"
  check "移行: 違う列だけ書く（update）" "update" "$(m objects sync --objects "$(src "$TAG sync2" 20260410000000)" --since 20260331000000 --commit true --extract items.0.state)"
  check "移行: 更新日時は送った値のまま" "$TAG sync2|2026-04-10" \
    "$(m sites entries get "$SITE" "$sid" --extract title)|$(m sites entries get "$SITE" "$sid" --extract modifiedDate | cut -c1-10)"
  check "移行: 書いた後に source がまた変わっても update（自分の書き込みを取り違えない。0.4.1）" "update|$TAG sync2b" \
    "$(m objects sync --objects "$(src "$TAG sync2b" 20260415000000)" --since 20260331000000 --commit true --extract items.0.state)|$(m sites entries get "$SITE" "$sid" --extract title)"
  m sites entries update "$SITE" "$sid" --set entry.title="$TAG here" >/dev/null
  check "移行: この MT で後から変えたものは書かない（targetChanged）" "targetChanged skip $TAG here" \
    "$(m objects sync --objects "$(src "$TAG sync3" 20260301000000)" --since 20260331000000 --commit true --extract items.0.state) $(m objects sync --objects "$(src "$TAG sync3" 20260301000000)" --since 20260331000000 --extract items.0.action) $(m sites entries get "$SITE" "$sid" --extract title)"
  m sites entries delete "$SITE" "$sid" --yes >/dev/null && ok "移行: 作った記事を消す"
elif printf '%s' "$out" | grep -qF 'Object sync is disabled'; then
  echo "skip - 移行（移行のスイッチが OFF。断り方だけ確かめた）"
  ok "移行: 設定が無ければ断る"
else
  ng "移行: objects sync（$out）"
fi

# --- 監査ログ ---
m sites entries delete "$SITE" "$entry" --yes >/dev/null
n=$(m audit-logs list --note "$TAG" --all --extract totalResults)
[ "$n" -ge 10 ] && ok "この流れの操作が監査ログに残っている（$n 件）" || ng "監査ログが少ない（$n 件）"
since=$(m audit-logs list --since "$(date +%F)" --until "$(date +%F)" --limit 1 --extract range.since)
[ -n "$since" ] && ok "日付の解釈が range に出る（今日 = $since から）" || ng "range が無い"
check "監査ログには失敗も残る" 404 "$(m audit-logs list --note "$TAG" --endpoint update_entry_author --failed true --extract items.0.status)"

echo "# $pass ok / $fail not ok"
[ "$fail" -eq 0 ]
