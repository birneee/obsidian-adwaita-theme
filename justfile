main:
    just css

# regenerate colors and icons from the libadwaita / adwaita-icon-theme pinned in flake.lock
generate:
    nix run .#update-generated

css:
    bash scripts/build-css.sh theme.css

# run all CI checks locally (same command as CI)
check:
    nix flake check -L

preview:
    inkscape -h 1080 src/preview/theme-preview.svg -o generated/theme-preview.png
    inkscape -h 288 src/preview/theme-preview.svg -o generated/theme-store-preview.png
    inkscape -h 720 src/preview/compare-window-buttons.svg -o generated/compare-window-buttons.png
    inkscape -h 720 src/preview/compare-tabs.svg -o generated/compare-tabs.png
    inkscape -h 720 src/preview/compare-font.svg -o generated/compare-font.png
    inkscape -h 720 src/preview/compare-color.svg -o generated/compare-color.png
    inkscape -h 720 src/preview/compare-icons.svg -o generated/compare-icons.png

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
    nixfmt --check flake.nix
    just --fmt --check --unstable

# format everything in place
fmt:
    stylelint 'src/**/*.scss' --fix
    prettier --write .
    nixfmt flake.nix
    just --fmt --unstable
