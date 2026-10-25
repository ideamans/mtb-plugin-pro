#!/usr/bin/env python3
"""拡張（このリポジトリ）と MT プラグイン MtbPro の約束を突き合わせる。

2つは別のリポジトリで、片方だけ直すとエラーにならずに食い違う（コマンドは
あるのにサーバは 404、送ったパラメータをサーバが読まない、など）。ここで見るのは:

  1. 拡張の各操作（メソッド・経路）が、プラグインの config.yaml にある
  2. プラグインのエンドポイントが、拡張のどれかの操作で呼べる（コマンドの漏れ）
  3. requires.endpoints が、プラグインのエンドポイント ID と一致する
  4. プラグインの各エンドポイントに OpenAPI の定義（OpenAPI.pm）がある
  5. 拡張が送るパラメータ名を、プラグインのコードが実際に読んでいる
  6. requires.mtPlugin.version がプラグインの版と一致する

プラグインの場所は MT_PLUGIN_DIR（既定は ../mt-plugin-mtb-pro）。無ければ飛ばす
（REQUIRE_CONTRACT=1 なら失敗にする。CI では両方を取ってきて必ず流す）。
"""
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PLUGIN = os.environ.get("MT_PLUGIN_DIR") or os.path.join(os.path.dirname(ROOT), "mt-plugin-mtb-pro")
BASE = os.path.join(PLUGIN, "plugins", "MtbPro")

# MT 本体が受け付ける共通のパラメータ（プラグインのコードは読まない）
CORE_PARAMS = {"saveRevision"}


def config_endpoints(text):
    """config.yaml の endpoints を (id, route, verb, openapi_handler) で取り出す。"""
    eps, cur = [], None
    for line in text.splitlines():
        m = re.match(r"^\s*-\s*$", line)
        if m:
            cur = {}
            eps.append(cur)
            continue
        m = re.match(r"^\s+(id|route|verb|openapi_handler):\s*'?([^']+?)'?\s*$", line)
        if m and cur is not None:
            cur[m.group(1)] = m.group(2)
    return [e for e in eps if "id" in e and "route" in e]


def read_param_names(code):
    """プラグインのコードが読むパラメータ名。読み方は3通りある:
    $app->param('x') / 手助けの関数（json_param($app, 'block')、_ts($app, 'since')）/
    名前の対応表（[ userId => 'author_id' ]）。"""
    names = set(re.findall(r"param\(\s*'(\w+)'", code))
    names |= set(re.findall(r"\(\s*\$app\s*,\s*'(\w+)'", code))
    names |= set(re.findall(r"\[\s*(\w+)\s*=>\s*'\w+'\s*\]", code))
    if "upload_info('file')" in code:
        names.add("file")
    return names


def self_test():
    """読み取りの規則が、読んでいないものまで読んだことにしていないか。"""
    code = "my $x = $app->param('a'); json_param( $app, 'b' ); [ cId => 'c_id' ], upload_info('file')"
    got = read_param_names(code)
    assert got == {"a", "b", "cId", "file"}, got
    assert "zzz" not in read_param_names(code)


def main():
    self_test()
    if not os.path.isdir(BASE):
        msg = f"MT プラグインが見つかりません（{BASE}）"
        if os.environ.get("REQUIRE_CONTRACT"):
            print(f"not ok - {msg}")
            return 1
        print(f"skip - {msg}。MT_PLUGIN_DIR で場所を渡せます")
        return 0

    cfg_text = open(os.path.join(BASE, "config.yaml"), encoding="utf-8").read()
    eps = config_endpoints(cfg_text)
    version = re.search(r"^version:\s*(\S+)", cfg_text, re.M).group(1)
    openapi = open(os.path.join(BASE, "lib", "MtbPro", "OpenAPI.pm"), encoding="utf-8").read()
    code = ""
    for dp, _, files in os.walk(os.path.join(BASE, "lib")):
        for f in files:
            if f.endswith(".pm"):
                code += open(os.path.join(dp, f), encoding="utf-8").read()
    read_params = read_param_names(code)

    spec = json.load(open(os.path.join(ROOT, "spec.json"), encoding="utf-8"))
    manifest = json.load(open(os.path.join(ROOT, "mtb-extension.json"), encoding="utf-8"))

    problems = []
    by_route = {(e["verb"].upper(), e["route"]): e for e in eps}
    covered = set()
    for c in spec["commands"]:
        name = " ".join(c["command"])
        for op in c["ops"]:
            route = re.sub(r"\{(\w+)\}", r":\1", op["path"])
            ep = by_route.get((op["method"].upper(), route))
            if not ep:
                problems.append(f"{name}: {op['method']} {route} がプラグインに無い（サーバは 404 を返す）")
                continue
            covered.add(ep["id"])
            for group in ("query", "body"):
                for p in op.get(group) or []:
                    if p["name"] in CORE_PARAMS:
                        continue
                    if p["name"] not in read_params:
                        problems.append(f"{name}: パラメータ {p['name']} をプラグインのコードが読んでいない（送っても無視される）")

    ids = {e["id"] for e in eps}
    for missing in sorted(ids - covered):
        problems.append(f"プラグインのエンドポイント {missing} を呼ぶコマンドが拡張に無い")

    required = set(manifest.get("requires", {}).get("endpoints") or [])
    if required != ids:
        if required - ids:
            problems.append(f"requires.endpoints にあるがプラグインに無い: {sorted(required - ids)}")
        if ids - required:
            problems.append(f"プラグインにあるが requires.endpoints に無い: {sorted(ids - required)}")

    for e in eps:
        handler = e.get("openapi_handler", "")
        sub = handler.rsplit("::", 1)[-1]
        if not sub.startswith("spec_"):
            problems.append(f"{e['id']}: openapi_handler が spec_<ID> の形ではない（{handler}）")
            continue
        eid = sub[len("spec_"):]
        if not re.search(r"(^\s+%s\s*=>\s*_spec\(|\$SPECS\{%s\})" % (re.escape(eid), re.escape(eid)), openapi, re.M):
            problems.append(f"{e['id']}: OpenAPI.pm に定義が無い")

    want = manifest.get("requires", {}).get("mtPlugin", {}).get("version")
    if want != version:
        problems.append(f"requires.mtPlugin.version {want} がプラグインの版 {version} と違う")

    for p in problems:
        print(f"not ok - {p}")
    print(f"{'ok' if not problems else 'not ok'} - 拡張の操作 {sum(len(c['ops']) for c in spec['commands'])} / プラグインのエンドポイント {len(eps)} / 問題 {len(problems)}")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
