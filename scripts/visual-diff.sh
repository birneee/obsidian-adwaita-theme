#!/usr/bin/env bash
# Screenshot the theme.css of a base revision and of the working tree, then compare.
# Usage: visual-diff.sh <obsidian binary> [base revision, default: main]
# Report: build/visual-diff/index.html (and summary.md)
set -euo pipefail

obsidian="$1"
base="${2:-main}"
work="build/visual-diff-work"
report="build/visual-diff"

rm -rf "$work" "$report"
mkdir -p "$work"
git show "$base:theme.css" >"$work/base.css"

node scripts/screenshots.mjs --screenshots-only --obsidian "$obsidian" --css "$work/base.css" --out "$work/before"
node scripts/screenshots.mjs --screenshots-only --obsidian "$obsidian" --css theme.css --out "$work/after"
node scripts/visual-diff.mjs "$work/before" "$work/after" "$report"
