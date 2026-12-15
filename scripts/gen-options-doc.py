#!/usr/bin/env python3
"""Generate docs/options.md from the Style Settings block in src/theme.scss.

Usage: gen-options-doc.py <theme.scss> > docs/options.md

The /* @settings ... */ block is YAML; this reads the small subset the theme
uses (a list of items with "key: value" lines), so it needs no YAML library.
"""

import re
import sys
from pathlib import Path

block = re.search(r"/\* @settings\n(.*?)\*/", Path(sys.argv[1]).read_text(), re.S)
if not block:
    sys.exit("no /* @settings */ block found")

items = []
for chunk in block.group(1).split("\n    -\n")[1:]:
    item = {}
    for line in chunk.splitlines():
        key, _, value = line.strip().partition(": ")
        item[key] = value
    items.append(item)

print("""<!-- This file is generated from src/theme.scss by scripts/gen-options-doc.py; DO NOT EDIT. -->

# Options

The theme works without any setup. With the [Style Settings](https://github.com/mgmeyers/obsidian-style-settings) plugin you can adjust it under `Settings > Community Plugins > Style Settings > Adwaita`.

To make everything bigger or smaller, zoom the whole window (`Ctrl +` / `Ctrl -`).
""")
for item in items:
    if item.get("type") == "heading":
        print(f"\n## {item['title']}\n")
    else:
        description = f": {item['description']}" if "description" in item else ""
        print(f"- **{item['title']}**{description}")
