# Everything is built and run with make. `nix develop` provides the tools,
# Obsidian and the pinned upstream sources; the Nix packages, checks and CI run
# the same targets. Files are only rebuilt when their inputs changed.
#
#   make                    theme.css, the rounded corners snippet and docs/options.md
#   make demo               Obsidian with the theme and the Showcase note, right
#                           on your desktop; reloads theme.css on change
#   make demo-nested        the same in a GNOME Shell in a window
#   make generate           generated/ from the pinned libadwaita and icon theme
#   make lint, make fmt
#   make check              everything CI checks (nix flake check)
#   make screenshots        screenshots, comparisons and clips in a real Obsidian
#   make gnome-screenshots  window screenshots in a headless GNOME Shell
#   make visual-diff        screenshot diff against BASE (default: main)
#   make obsidian-compat VERSION=1.16.0
#   make nixos-test         NixOS VM with GNOME and the Home Manager module (KVM)
#   make install OBSIDIAN_HOME=<vault>, make watch
#   make check-preview, make release-notes VERSION=1.0.0   (Release workflow)

SHELL := bash
.SHELLFLAGS := -euo pipefail -c
.DELETE_ON_ERROR:
.SUFFIXES:

OBSIDIAN ?= obsidian
# Obsidian with a transparent window (rounded corners), set by nix develop
OBSIDIAN_TRANSPARENT ?= $(OBSIDIAN)
# plugin folders for the demo (GNOME Integration, Style Settings), set by nix develop
DEMO_PLUGINS ?=
BASE ?= main
XVFB := xvfb-run -a -s "-screen 0 1400x900x24"

GENERATED := generated/_adwaita_colors.scss generated/_adwaita_metrics.scss generated/_adwaita_icons.scss
CSS := theme.css snippets/adwaita-rounded-corners.css
# make can't handle spaces in file names, escape them
VAULT := $(shell find tests/vault -type f 2>/dev/null | sed 's/ /\\ /g')

all: $(CSS) docs/options.md

# --- CSS ---------------------------------------------------------------------

sass = { echo '/* This file is generated; DO NOT EDIT. */'; sass --no-source-map --style=expanded $(1); } > $(2)

theme.css: src/theme.scss $(GENERATED)
	$(call sass,$<,$@)

snippets/adwaita-rounded-corners.css: src/snippets/rounded-corners.scss generated/_adwaita_metrics.scss
	@mkdir -p $(@D)
	$(call sass,$<,$@)

# the options documentation, from the Style Settings block
docs/options.md: scripts/gen-options-doc.py src/theme.scss
	python3 $^ > $@

# --- generated/ from upstream ------------------------------------------------

# The upstream sources are Nix store paths (nix develop sets them). A stamp
# with the paths makes generated/ depend on them: rebuilt when nixpkgs updates.
# Without them, the committed generated/ is used as it is.
ifdef LIBADWAITA_SRC
UPSTREAM := build/upstream
$(shell mkdir -p build; echo '$(LIBADWAITA_SRC) $(ICON_THEME_SRC)' | cmp -s - $(UPSTREAM) \
  || echo '$(LIBADWAITA_SRC) $(ICON_THEME_SRC)' > $(UPSTREAM))

generated/_adwaita_colors.scss: scripts/gen-adwaita-colors.py $(UPSTREAM)
	python3 $< $(LIBADWAITA_SRC) $@

generated/_adwaita_metrics.scss: scripts/gen-adwaita-metrics.py $(UPSTREAM)
	python3 $< $(LIBADWAITA_SRC) $@

generated/_adwaita_icons.scss: scripts/gen-adwaita-icons.sh src/adwaita-icons.txt $(UPSTREAM)
	bash $< $(ICON_THEME_SRC) src/adwaita-icons.txt $@

generate: $(GENERATED)
else
generate:
	$(error make generate needs the pinned libadwaita and icon theme sources, run it in `nix develop`)
endif

# --- lint --------------------------------------------------------------------

lint:
	stylelint 'src/**/*.scss'
	prettier --check .
	shellcheck scripts/*.sh
	nixfmt --check flake.nix nix/*.nix

fmt:
	stylelint 'src/**/*.scss' --fix
	prettier --write .
	nixfmt flake.nix nix/*.nix

check:
	nix flake check -L

# --- screenshots and tests in a real Obsidian --------------------------------

generated/screenshots/.done: theme.css manifest.json scripts/screenshots.mjs generated/_adwaita_metrics.scss $(VAULT)
	$(XVFB) node scripts/screenshots.mjs --obsidian $(OBSIDIAN)
	touch $@

screenshots: generated/screenshots/.done

# the committed theme store preview must look like the new one (Release
# workflow); report in build/check-preview/report
check-preview: screenshots
	@rm -rf build/check-preview && mkdir -p build/check-preview/committed build/check-preview/new
	@git show HEAD:generated/theme-store-preview.png > build/check-preview/committed/theme-store-preview.png
	@cp generated/theme-store-preview.png build/check-preview/new/
	@node scripts/visual-diff.mjs build/check-preview/committed build/check-preview/new build/check-preview/report --check \
	  || { echo "generated/theme-store-preview.png is out of date, commit the new one" >&2; exit 1; }

# the release notes of VERSION: its section in CHANGELOG.md
release-notes:
	@notes=$$(awk '/^## /{p = $$2 == "$(VERSION)"; next} p' CHANGELOG.md); \
	test -n "$$notes" || { echo "CHANGELOG.md has no section '## $(VERSION)'" >&2; exit 1; }; \
	printf '%s\n' "$$notes"

build/gnome-screenshots/.done: $(CSS) manifest.json scripts/screenshots.mjs scripts/gnome-session.sh $(VAULT) $(wildcard tests/gnome-shell/*/* tests/gnome-shell/*/*/*)
	bash scripts/gnome-session.sh node scripts/screenshots.mjs --desktop --obsidian $(OBSIDIAN_TRANSPARENT) --out $(@D)
	touch $@

gnome-screenshots: build/gnome-screenshots/.done

DEMO := node scripts/screenshots.mjs --demo --obsidian $(OBSIDIAN_TRANSPARENT) $(addprefix --plugin ,$(DEMO_PLUGINS))

demo: $(CSS)
	$(DEMO)

demo-nested: $(CSS)
	GNOME_DEVKIT=1 bash scripts/gnome-session.sh $(DEMO)

visual-diff: theme.css
	$(XVFB) bash scripts/visual-diff.sh $(OBSIDIAN) $(BASE)

obsidian-compat: theme.css
	$(XVFB) bash scripts/obsidian-compat.sh $(OBSIDIAN) $(or $(VERSION),$(error VERSION=x.y.z is missing))

nixos-test:
	nix build .#nixos-test -L

# --- local install -----------------------------------------------------------

install: theme.css
	@test -d "$(OBSIDIAN_HOME)/.obsidian" || { echo "OBSIDIAN_HOME must be a vault (with .obsidian/)" >&2; exit 1; }
	install -Dm644 -t "$(OBSIDIAN_HOME)/.obsidian/themes/Adwaita" theme.css manifest.json

watch:
	watchexec -w src -w generated -- $(MAKE) install

clean:
	rm -rf build generated/screenshots generated/videos

.PHONY: all generate lint fmt check screenshots check-preview release-notes gnome-screenshots demo demo-nested visual-diff obsidian-compat nixos-test install watch clean
