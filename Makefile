.PHONY: install link uninstall run check build-quickshell help

help:
	@echo "make install           install everything (asks before sudo)"
	@echo "make link              install as a symlink to this repo (for development)"
	@echo "make uninstall         remove the installed config"
	@echo "make run               run the bar straight from this repo, without installing"
	@echo "make check             syntax-check the scripts"
	@echo "make build-quickshell  build Quickshell from source (Debian/Ubuntu)"

install:
	./install.sh

link:
	./install.sh --link

uninstall:
	./uninstall.sh

# Stops an installed copy first: two instances would both claim the notification server.
run:
	-qs kill -c material >/dev/null 2>&1
	qs -p material

check:
	bash -n install.sh uninstall.sh scripts/build-quickshell.sh
	python3 -m py_compile material/wifi.py material/palette.py
	@rm -rf material/__pycache__
	@echo ok

build-quickshell:
	./scripts/build-quickshell.sh
