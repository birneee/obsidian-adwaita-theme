#!/usr/bin/env bash
# Compile src/theme.scss to a CSS file (default: theme.css).
# Compiled with Dart Sass. Used by `just css`, `nix run .#update-css` and the
# `theme` flake package,
# so all of them produce exactly the same output.
set -euo pipefail

out="${1:-theme.css}"
css="$(sass --no-source-map --style=expanded src/theme.scss)"
printf '%s\n%s\n' "/* This file is generated; DO NOT EDIT. */" "$css" >"$out"
