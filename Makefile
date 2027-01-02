.PHONY: install check
check:
	sha256sum --strict --quiet -c SHA256SUMS
install: check
	bash install.sh "$$PREFIX"
