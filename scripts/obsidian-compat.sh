#!/usr/bin/env bash
# Test the theme against another Obsidian version. Started by hand, never fails
# the build: it writes a report to build/obsidian-compat/.
#
# Usage: obsidian-compat.sh <pinned obsidian binary> <version, e.g. 1.16.0>
#
# 1. downloads the official Obsidian <version> (Linux tar.gz from GitHub)
# 2. takes the screenshots with the pinned and with the new Obsidian and
#    compares them (same theme.css)
# 3. lists theme selectors that match the default layout in the pinned
#    version but no longer in the new one, a hint for broken rules
#
# The downloaded build is a generic Linux binary: it runs on Ubuntu (CI),
# not directly on NixOS (use steam-run or a FHS shell there).
set -euo pipefail

pinned="$1"
version="${2:?usage: obsidian-compat.sh <pinned obsidian> <version>}"
work="build/obsidian-compat-work"
report="build/obsidian-compat"

rm -rf "$work" "$report"
mkdir -p "$work/obsidian-$version"
url="https://github.com/obsidianmd/obsidian-releases/releases/download/v$version/obsidian-$version.tar.gz"
if ! curl -fsSL -o "$work/obsidian.tar.gz" "$url"; then
    echo "Obsidian $version has no public Linux download ($url)." >&2
    echo "Insider (Catalyst) versions are not published on GitHub." >&2
    exit 1
fi
tar -xzf "$work/obsidian.tar.gz" -C "$work/obsidian-$version" --strip-components=1
new="$work/obsidian-$version/obsidian"

node scripts/screenshots.mjs --screenshots-only --obsidian "$pinned" \
    --out "$work/pinned" --selectors "$work/pinned-selectors.json"
node scripts/screenshots.mjs --screenshots-only --obsidian "$new" --port 9334 \
    --out "$work/new" --selectors "$work/new-selectors.json"
node scripts/visual-diff.mjs "$work/pinned" "$work/new" "$report"

# shellcheck disable=SC2016 # JavaScript, not shell
node -e '
const [a, b, out, version] = process.argv.slice(1);
const pinned = require(require("path").resolve(a));
const next = require(require("path").resolve(b));
const lost = Object.keys(pinned).filter((s) => pinned[s] && !next[s]);
const md = [
  `## Selectors that stopped matching in Obsidian ${version}`,
  "",
  lost.length ? lost.map((s) => "- `" + s + "`").join("\n") : "None. All selectors that matched before still match.",
  "",
].join("\n");
require("fs").appendFileSync(out, "\n" + md);
console.log(md);
' "$work/pinned-selectors.json" "$work/new-selectors.json" "$report/summary.md" "$version"

echo "report: $report/index.html, $report/summary.md"
