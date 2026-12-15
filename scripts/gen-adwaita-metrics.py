#!/usr/bin/env python3
"""Generate generated/_adwaita_metrics.scss from the libadwaita source.

Usage: gen-adwaita-metrics.py <libadwaita-source-dir> <output-file>

Radii, spacings, the state colors (hover, active, selected, button, trough)
and the check mark that libadwaita defines, as Sass variables named $adw-<name>, so the theme uses no
hand-copied numbers. Values that refer to other variables stay expressions
and are evaluated by Sass; var(--x) becomes var(--adwaita-x), our naming of
the generated colors.

The script fails loudly if libadwaita changes in a way it can't read.
"""

import re
import sys
from pathlib import Path

# global Sass variables, by file
VARIABLES = {
    "_common.scss": [
        "button_radius",
        "card_radius",
        "menu_radius",
        "menu_margin",
        "menu_padding",
        "popover_radius",
        "dialog_radius",
    ],
    "_colors.scss": [
        "hover_color",
        "active_color",
        "selected_color",
        "selected_hover_color",
        "selected_active_color",
        "trough_color",
        "trough_hover_color",
        "trough_active_color",
        "slider_color",
        "slider_hover_color",
    ],
    "widgets/_buttons.scss": [
        "button_color",
        "button_hover_color",
        "button_active_color",
    ],
    "widgets/_checks.scss": [
        "check_radius",
    ],
}

# values inside rules: (name, file, regex with one group)
RULES = [
    # window corner radius (CSS variable on :root)
    ("window_radius", "_common.scss", r"--window-radius: #\{(.+?)\};"),
    # header bar: min-height and the padding of its content box
    ("headerbar_min_height", "widgets/_header-bar.scss", r"^headerbar \{\n  min-height: ([^;]+);"),
    ("headerbar_padding", "widgets/_header-bar.scss", r"> windowhandle > box \{\n    padding: ([^;]+);"),
    # unfocused window: header bar content is dimmed
    ("headerbar_backdrop_opacity", "widgets/_header-bar.scss", r"> windowhandle \{[^}]*?filter: opacity\(([^)]+)\);"),
    # window buttons: spacing between buttons, button padding, circle padding
    ("windowcontrols_spacing", "widgets/_header-bar.scss", r"^windowcontrols \{\n  border-spacing: ([^;]+);"),
    ("windowcontrols_button_padding", "widgets/_header-bar.scss", r"^windowcontrols \{.*?> button \{\n    min-width: [^;]+;\n    padding: ([^;]+);"),
    ("windowcontrols_image_padding", "widgets/_header-bar.scss", r"^windowcontrols \{.*?> image \{[^}]*?padding: ([^;]+);"),
    # popovers (menus): shadow of the contents box
    ("popover_shadow", "widgets/_popovers.scss", r"> contents \{.*?box-shadow: ([^;]+);"),
    # tabs in a tab bar
    ("tab_min_height", "widgets/_tab-view.scss", r"min-height: (\d+px);\n\n    > tab"),
    # menu items
    ("menuitem_min_height", "widgets/_menus.scss", r"min-height: ([^;]+);\n[^\n]*\n    padding: 0 \$menu_padding;"),
    # check boxes: icon size, padding around it, and the check mark
    ("check_icon_size", "widgets/_checks.scss", r"^check,\nradio \{.*?-gtk-icon-size: ([^;]+);"),
    ("check_padding", "widgets/_checks.scss", r"^check,\nradio \{.*?\n  padding: ([^;]+);"),
    ("check_mark_path", "assets/check.svg", r'\sd="([^"]+)"'),
    # switches: track radius and padding, slider size and shadow
    ("switch_radius", "widgets/_switch.scss", r"^switch \{.*?border-radius: ([^;]+);"),
    ("switch_padding", "widgets/_switch.scss", r"^switch \{.*?\n  padding: ([^;]+);"),
    ("switch_slider_size", "widgets/_switch.scss", r"> slider \{\n    min-width: ([^;]+);"),
    ("switch_slider_shadow", "widgets/_switch.scss", r"> slider \{.*?box-shadow: ([^;]+);"),
]


def sass_name(name: str) -> str:
    return "$adw-" + name.replace("_", "-")


def translate(value: str) -> str:
    value = " ".join(value.split())  # multi-line values on one line
    value = re.sub(r"\$([a-z_]+)", lambda m: sass_name(m.group(1)), value)
    value = re.sub(r"var\(--([a-z-]+)\)", r"var(--adwaita-\1)", value)
    return re.sub(r"\bRGB\(", "rgb(", value)


def main(src_dir: str, out_file: str) -> None:
    stylesheet = Path(src_dir) / "src" / "stylesheet"
    lines = []
    missing = []

    for file, names in VARIABLES.items():
        text = (stylesheet / file).read_text()
        for name in names:
            m = re.search(rf"^\${name}:\s*(.+?);", text, re.M)
            if not m:
                missing.append(f"{file}: ${name}")
                continue
            lines.append(f"{sass_name(name)}: {translate(m.group(1))}; // {file}")

    for name, file, pattern in RULES:
        text = (stylesheet / file).read_text()
        m = re.search(pattern, text, re.M | re.S)
        if not m:
            missing.append(f"{file}: {name}")
            continue
        value = f'"{m.group(1)}"' if name.endswith("_path") else translate(m.group(1))
        lines.append(f"{sass_name(name)}: {value}; // {file}")

    if missing:
        sys.exit("not found in libadwaita (did the stylesheet change?):\n  " + "\n  ".join(missing))

    out = "// This file is generated by scripts/gen-adwaita-metrics.py; DO NOT EDIT.\n\n" + "\n".join(lines) + "\n"
    Path(out_file).write_text(out)


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
