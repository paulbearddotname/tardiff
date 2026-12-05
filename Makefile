TOOL = tardiff

PREFIX ?= /usr/local
BINDIR ?= $(PREFIX)/bin
MANDIR ?= $(PREFIX)/share/man/man1

.PHONY: all install uninstall lint test

all:

install:
	install -d "$(DESTDIR)$(BINDIR)" "$(DESTDIR)$(MANDIR)"
	install -m 755 $(TOOL) "$(DESTDIR)$(BINDIR)/"
	install -m 644 $(TOOL).1 "$(DESTDIR)$(MANDIR)/"

uninstall:
	rm -f -- "$(DESTDIR)$(BINDIR)/$(TOOL)" "$(DESTDIR)$(MANDIR)/$(TOOL).1"

lint:
	./lint

test:
	./test
