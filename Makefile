# Makefile for niori.el
#
# Targets:
#   make check    run the ERT test suite
#   make compile  byte-compile every source file
#   make clean    remove build products
#   make install  install the standalone app under PREFIX (default ~/.local)

EMACS ?= emacs

MAKEINFO ?= makeinfo
GPG ?= gpg
SHA256SUM ?= sha256sum
GPG_SIGNING_KEY ?=

VERSION := 0.1.8
DIST := niori-$(VERSION)
STANDALONE := $(DIST)-standalone

ELS := $(wildcard *.el)
TESTS := $(wildcard tests/test-*.el)
PREFIX ?= $(HOME)/.local

.PHONY: check compile clean install docs dist

check:
	$(EMACS) -Q --batch -L . -L tests \
	  -l tests/niori-test-helper.el \
	  $(foreach test,$(TESTS),-l $(test)) \
	  -f ert-run-tests-batch-and-exit

compile:
	$(EMACS) -Q --batch -L . -f batch-byte-compile $(ELS)

clean:
	rm -f -- *.elc tests/*.elc
	rm -rf -- $(DIST) $(STANDALONE) \
	  $(DIST).tar.gz $(STANDALONE).tar.gz $(STANDALONE).zip \
	  SHA256SUMS SHA256SUMS.asc

docs: niori.info dir
niori.info: niori.texi
	$(MAKEINFO) --no-split niori.texi
dir: niori.info
	install-info --info-dir=. niori.info

install: compile
	install -Dm755 bin/niori $(PREFIX)/bin/niori
	install -d $(PREFIX)/share/emacs/site-lisp/niori
	install -m644 $(ELS) *.elc $(PREFIX)/share/emacs/site-lisp/niori/
	install -m644 niori.info dir $(PREFIX)/share/emacs/site-lisp/niori/
	install -d $(PREFIX)/share/emacs/site-lisp/niori/tests $(PREFIX)/share/emacs/site-lisp/niori/icons
	install -m644 tests/*.el $(PREFIX)/share/emacs/site-lisp/niori/tests/
	install -m644 icons/* $(PREFIX)/share/emacs/site-lisp/niori/icons/
	install -Dm644 icons/niori.png $(PREFIX)/share/icons/hicolor/64x64/apps/niori.png
	sed 's|^Exec=.*|Exec=$(PREFIX)/bin/niori|' etc/niori.desktop \
	  > $(PREFIX)/share/applications/niori.desktop
	@echo "Installed niori under $(PREFIX) (restart your session to see the menu entry)"

# Build source and standalone release archives.
dist: clean
	$(MAKE) compile docs
	mkdir -p $(DIST) $(STANDALONE)
	cp -r $(ELS) bin etc icons snippets LICENSE README.md \
	  ARCHITECTURE.md ROADMAP.md Makefile niori.info dir niori.texi \
	  $(DIST)/
	cp -r $(ELS) bin etc icons snippets LICENSE README.md \
	  ARCHITECTURE.md ROADMAP.md Makefile niori.info dir niori.texi \
	  THIRD-PARTY-LICENSES.md vendor \
	  $(STANDALONE)/
	tar czf $(DIST).tar.gz $(DIST)
	tar czf $(STANDALONE).tar.gz $(STANDALONE)
	zip -qr $(STANDALONE).zip $(STANDALONE)
	$(SHA256SUM) $(DIST).tar.gz $(STANDALONE).tar.gz \
	  $(STANDALONE).zip > SHA256SUMS
	$(GPG) $(if $(GPG_SIGNING_KEY),--local-user "$(GPG_SIGNING_KEY)") \
	  --armor --detach-sign --output SHA256SUMS.asc SHA256SUMS
	rm -rf $(DIST) $(STANDALONE)
	@echo "Release archives, checksums and signature ready."
