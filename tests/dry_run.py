#!/usr/bin/env python3
"""拡張のコマンドが「何を送るか」を、mtb の --dry-run の出力で確かめる。

tests/dry-run.txt に「## 名前 / $ コマンド / 期待する出力」の組を並べる。
mtb を、この拡張だけを読む切り離した環境（一時的な設定ディレクトリ・架空の
接続先・ダミーのトークン・英語）で動かすので、利用者の設定に左右されない。

    python3 tests/dry_run.py            # 突き合わせる
    UPDATE=1 python3 tests/dry_run.py   # 期待する出力を今の出力で書き直す（差分を必ず読むこと）

MTB に mtb の場所を渡せる（既定は PATH の mtb）。
"""
import os
import re
import shlex
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CASES = os.path.join(ROOT, "tests", "dry-run.txt")


def parse(text):
    cases, cur = [], None
    for line in text.splitlines():
        if line.startswith("## "):
            cur = {"name": line[3:].strip(), "cmd": None, "want": []}
            cases.append(cur)
        elif cur is not None and cur["cmd"] is None and line.startswith("$ mtb "):
            cur["cmd"] = line[len("$ mtb "):]
        elif cur is not None and cur["cmd"] is not None:
            cur["want"].append(line)
    for c in cases:
        while c["want"] and c["want"][-1] == "":
            c["want"].pop()
        if c["cmd"] is None:
            sys.exit(f"{c['name']}: '$ mtb ...' の行がありません")
    return cases


def run(mtb, cmd, env):
    args = [mtb] + shlex.split(cmd) + ["--dry-run"]
    p = subprocess.run(args, cwd=ROOT, env=env, capture_output=True, text=True)
    out = p.stdout.rstrip("\n").split("\n") if p.stdout.strip() else []
    if p.returncode != 0:
        out.append(f"! exit {p.returncode}: {p.stderr.strip()}")
    return out


def main():
    mtb = os.environ.get("MTB", "mtb")
    text = open(CASES, encoding="utf-8").read()
    cases = parse(text)
    with tempfile.TemporaryDirectory() as cfg:
        env = dict(os.environ)
        for k in [k for k in env if k.startswith("MTB_")]:
            del env[k]
        env.update({
            "MTB_CONFIG_DIR": cfg,
            "MTB_EXTENSIONS_PATH": ROOT,
            "MTB_BASE_URL": "https://mt.example.test/cgi-bin/mt/mt-data-api.cgi",
            "MTB_ACCESS_TOKEN": "dummy",
            "MTB_LANG": "en",
        })
        failed = 0
        got_all = {}
        for c in cases:
            got = run(mtb, c["cmd"], env)
            got_all[c["name"]] = got
            if got != c["want"]:
                failed += 1
                print(f"not ok - {c['name']}\n  $ mtb {c['cmd']}")
                print("  want:\n" + "\n".join("    " + l for l in c["want"]))
                print("  got:\n" + "\n".join("    " + l for l in got))
            else:
                print(f"ok - {c['name']}")
    if os.environ.get("UPDATE"):
        out = []
        for c in cases:
            out += [f"## {c['name']}", f"$ mtb {c['cmd']}"] + got_all[c["name"]] + [""]
        head = text.split("\n## ", 1)[0]
        open(CASES, "w", encoding="utf-8").write(head.rstrip("\n") + "\n\n" + "\n".join(out))
        print("期待する出力を書き直しました。git diff で確かめること")
        return 0
    print(f"{len(cases) - failed}/{len(cases)} ok")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
