#!/usr/bin/env bash
# Movable Type Advanced（Enterprise.pack）が要るコマンドを、本物の MT で流す（手動。CI の MT には Enterprise.pack が無い）。
# 手元の MTA は ../mt-launcher で立てる（cd ../mt-launcher && ./launcher up mta && ./launcher up mta-ldap --keep）。
#
#   MTB_PROFILE=mt-launcher MTB_LDAP_PROFILE=mt-launcher-ldap make e2e-mta
#     MTB_PROFILE       MT 認証の MTA（利用者の一括処理を試す）
#     MTB_LDAP_PROFILE  LDAP 認証・外部ユーザー管理の MTA（同期を試す。省くと飛ばす）
#
# 作った利用者は名前に印を付け、最後に消す。
set -euo pipefail

MTB=${MTB:-mtb}
P=${MTB_PROFILE:?MTB_PROFILE に MT 認証の MTA のプロファイルを}
L=${MTB_LDAP_PROFILE:-}
TAG="mtae2e$(date +%s)"
ROOT=$(cd "$(dirname "$0")/.." && pwd)
export MTB_EXTENSIONS_PATH=$ROOT MTB_AUDIT_NOTE="$TAG" MTB_LANG=en

pass=0; fail=0
ok() { pass=$((pass + 1)); echo "ok - $1"; }
ng() { fail=$((fail + 1)); echo "not ok - $1"; }
check() { if [ "$2" = "$3" ]; then ok "$1"; else ng "$1（want: $2 / got: $3）"; fi; }
refuses() { local name=$1 want=$2 out; shift 2
  if out=$("$MTB" "$@" 2>&1); then ng "$name（成功してしまった）"
  elif printf '%s' "$out" | grep -qF -- "$want"; then ok "$name"; else ng "$name（want: $want / got: $out）"; fi; }
m() { "$MTB" --profile "$P" "$@"; }

echo "# $TAG"
check "Enterprise.pack がある" true "$(m directory get --extract enterprise)"
check "MT 認証なので一括処理が使える" true "$(m directory get --extract bulkImportExport)"
usable() { "$MTB" --profile "$1" endpoint-policy get | python3 -c 'import json,sys; i={x["id"]: x for x in json.load(sys.stdin)["items"]}[sys.argv[1]]; print(str(i["usable"]).lower(), ",".join(i["blockedBy"]))' "$2"; }
check "カタログ: Enterprise.pack がある" true "$(m endpoint-policy get --extract enterprise)"
check "カタログ: 一括の取り込みは使える" "true " "$(usable "$P" import_users_bulk)"
check "カタログ: MT 認証では同期は使えない（ldap）" "false ldap" "$(usable "$P" synchronize_directory)"

# --- 一括の取り込み・書き出し ---
rows="[{\"command\":\"register\",\"name\":\"${TAG}_a\",\"displayName\":\"一括 テスト\",\"email\":\"a@example.com\",\"language\":\"ja\",\"password\":\"E2e-Pass-${TAG}\"}]"
check "確かめるだけなら書かない" success "$(m users bulk import --users "$rows" --validate-only true --extract status)"
check "確かめただけでは作られていない" 0 "$(m users list --search "${TAG}_a" --extract totalResults)"
check "登録する" 1 "$(m users bulk import --users "$rows" --extract created)"
check "同じ名前は行ごとに断る" failed "$(m users bulk import --users "$rows" --extract status)"
check "UTF-8 で書き出す（日本語が読める）" 1 "$(m users bulk export --output csv --extract csv | grep -c "${TAG}_a,${TAG}_a,\"一括 テスト\"")"
printf 'command,user name,display name,email,language,password\nregister,%s_b,シフト JIS,b@example.com,ja,E2e-Pass-%s\n' "$TAG" "$TAG" | iconv -f UTF-8 -t SHIFT_JIS > "/tmp/$TAG.csv"
check "Shift_JIS の CSV（register が6列）を取り込む" 1 "$(m users bulk import --file "/tmp/$TAG.csv" --extract created)"
check "表示名が化けない" "シフト JIS" "$(m users list --search "${TAG}_b" --extract items.0.displayName)"
check "監査ログに初期パスワードが残らない" 0 "$(m audit-logs list --note "$TAG" --endpoint import_users_bulk --limit 50 | grep -c "E2e-Pass" || true)"
del="[{\"command\":\"delete\",\"name\":\"${TAG}_a\"},{\"command\":\"delete\",\"name\":\"${TAG}_b\"}]"
check "消す（片付け）" 2 "$(m users bulk import --users "$del" --extract deleted)"
rm -f "/tmp/$TAG.csv"
refuses "MT 認証では同期できない（409・権限の問題ではないと言う）" "not a permission problem" --profile "$P" directory synchronize

# --- LDAP ---
if [ -n "$L" ]; then
  check "LDAP の設定に問題が無い" true "$("$MTB" --profile "$L" directory get --extract ok)"
  check "LDAP につながる" true "$("$MTB" --profile "$L" directory get --test true --extract test.connected)"
  check "カタログ: LDAP なら同期が使える" "true " "$(usable "$L" synchronize_directory)"
  check "同期する（変わったものとログを返す）" success "$("$MTB" --profile "$L" directory synchronize --extract status)"
  refuses "外部ユーザー管理では一括の取り込みを断る" "external user management" --profile "$L" users bulk import --users '[{"command":"delete","name":"x"}]'
else
  echo "# MTB_LDAP_PROFILE が無いので LDAP は飛ばす"
fi

echo "# $pass ok, $fail not ok"
[ "$fail" -eq 0 ]
