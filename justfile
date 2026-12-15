main:
    just css

# regenerate colors and icons from the libadwaita / adwaita-icon-theme pinned in flake.lock
generate:
    nix run .#update-generated

css:
    bash scripts/build-css.sh

# run all CI checks locally (same command as CI)
check:
    nix flake check -L

# README screenshots, comparisons, store preview and animation clips in a real Obsidian
screenshots:
    nix run .#screenshots

# window screenshots in a headless GNOME Shell: rounded corners, focus, next to GNOME Text Editor
gnome-screenshots:
    nix run .#gnome-screenshots

# NixOS VM test: GNOME session with the Home Manager module (needs KVM), screenshots in result/
nixos-test:
    nix build .#nixos-test -L

# test the theme with another Obsidian version: build/obsidian-compat/index.html
obsidian-compat version:
    nix run .#obsidian-compat -- {{ version }}

# compare screenshots against a base revision: build/visual-diff/index.html
visual-diff base="main":
    nix run .#visual-diff -- {{ base }}

watch:
    watchexec -e scss -- bash -c "just css; just install"

install:
    #!/usr/bin/env bash
    if ! [[ -d "${OBSIDIAN_HOME}" ]]; then
        echo "failed to install: environment variable OBSIDIAN_HOME not set or does not exist"; exit 1
    fi
    if ! [ -d "${OBSIDIAN_HOME}/.obsidian" ]; then
        echo "failed to install: \$OBSIDIAN_HOME/.obsidian does not exist"; exit 1
    fi
    mkdir -p "${OBSIDIAN_HOME}/.obsidian/themes/Adwaita"
    cp manifest.json "${OBSIDIAN_HOME}/.obsidian/themes/Adwaita/manifest.json"
    cp theme.css "${OBSIDIAN_HOME}/.obsidian/themes/Adwaita/theme.css"
    echo "installed at ${OBSIDIAN_HOME}/.obsidian/themes/Adwaita"

# check formatting and lint (part of `just check`)
lint:
    stylelint 'src/**/*.scss'
    prettier --check .
    shellcheck scripts/*.sh
    nixfmt --check flake.nix nix/*.nix
    just --fmt --check --unstable

# format everything in place
fmt:
    stylelint 'src/**/*.scss' --fix
    prettier --write .
    nixfmt flake.nix nix/*.nix
    just --fmt --unstable
