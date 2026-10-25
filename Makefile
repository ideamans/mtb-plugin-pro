MTB ?= mtb

.PHONY: validate install

validate:
	$(MTB) extensions validate .

install: validate
	$(MTB) extensions install . --force
