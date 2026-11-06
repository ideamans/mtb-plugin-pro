MTB ?= mtb

.PHONY: test validate dry-run contract e2e e2e-mta install dist

# 手元とCIで流すもの。e2e（本物の MT が要る）は含まない。
test: validate dry-run contract

# マニフェスト・定義・既存コマンドとの衝突・同梱の Claude Code のプラグイン（版と書式）
validate:
	$(MTB) extensions validate . --strict

# 各コマンドが送るもの（メソッド・パス・パラメータ）を --dry-run で突き合わせる
dry-run:
	MTB=$(MTB) python3 -I tests/dry_run.py

# MT プラグイン MtbPro との約束（経路・ID・OpenAPI・パラメータ名・版）。
# 既定は ../mt-plugin-mtb-pro を見る。無ければ飛ばす（REQUIRE_CONTRACT=1 で失敗にする）
contract:
	python3 -I tests/contract.py

# 本物の MT に対して一通り流す。MTB_PROFILE にシステム管理者のプロファイルを渡す
e2e:
	MTB=$(MTB) tests/e2e.sh

# Movable Type Advanced（Enterprise.pack）が要るもの。MTB_PROFILE に MT 認証の MTA、MTB_LDAP_PROFILE に LDAP の MTA
e2e-mta:
	MTB=$(MTB) tests/e2e-mta.sh

install: validate
	$(MTB) extensions install . --force

# 購入者に渡す zip（dist/mtb-pro-<版>.zip）。展開したディレクトリを `mtb extensions install` に渡す。
# 入れるのは拡張に要るものだけ（テストと開発用のファイルは入れない）
VERSION := $(shell python3 -c 'import json;print(json.load(open("mtb-extension.json"))["version"])')
dist: validate
	rm -rf dist/mtb-pro dist/mtb-pro-$(VERSION).zip && mkdir -p dist/mtb-pro
	cp -R mtb-extension.json spec.json llm.md LICENSE README.md plugins .claude-plugin dist/mtb-pro/
	find dist/mtb-pro -name .DS_Store -delete
	cd dist && zip -qr mtb-pro-$(VERSION).zip mtb-pro
	@echo dist/mtb-pro-$(VERSION).zip
