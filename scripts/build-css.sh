#!/usr/bin/env bash
# Compile the SCSS with Dart Sass into <dir> (default: the repository root):
#   theme.css                              the theme
#   snippets/adwaita-rounded-corners.css   CSS snippet for rounded corners
# Used by `just css`, `nix run .#update-css` and the `theme` flake package,
# so all of them produce exactly the same output.
set -euo pipefail

dir="${1:-.}"
header="/* This file is generated; DO NOT EDIT. */"
compile() {
    css="$(sass --no-source-map --style=expanded "$1")"
    mkdir -p "$(dirname "$2")"
    printf '%s\n%s\n' "$header" "$css" >"$2"
}
compile src/theme.scss "$dir/theme.css"
compile src/snippets/rounded-corners.scss "$dir/snippets/adwaita-rounded-corners.css"
