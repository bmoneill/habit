PREFIX ?= /usr/local

TARG=habit

all:

install:
	mkdir -p "$(DESTDIR)$(PREFIX)/bin"
	cp -f $(TARG) "$(DESTDIR)$(PREFIX)/bin/$(TARG)"
	chmod 755 "$(DESTDIR)$(PREFIX)/bin/$(TARG)"
	mkdir -p "$(DESTDIR)$(PREFIX)/share/man/man1"
	cp -f $(TARG).1 "$(DESTDIR)$(PREFIX)/share/man/man1/$(TARG).1"
	chmod 644 "$(DESTDIR)$(PREFIX)/share/man/man1/$(TARG).1"

uninstall:
	rm -f "$(DESTDIR)$(PREFIX)/bin/$(TARG)"
	rm -f "$(DESTDIR)$(PREFIX)/share/man/man1/$(TARG).1"

test:
	./tests/test.sh

.PHONY: all install uninstall test
