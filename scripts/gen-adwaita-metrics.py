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
        "menu_radius",
        "menu_margin",
        "menu_padding",
        "popover_radius",
        "backdrop_transition",
    ],
    "_colors.scss": [
        "hover_color",
        "selected_color",
        "selected_active_color",
        "trough_color",
        "trough_hover_color",
        "trough_active_color",
        "slider_color",
        "slider_hover_color",
        "tooltip_border_color",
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
    # dimmed labels (opacity)
    ("dim_opacity", "_colors.scss", r"--dim-opacity: ([^;]+);"),
    # icons and buttons
    ("icon_size", "_common.scss", r"\.normal-icons \{\n  -gtk-icon-size: ([^;]+);"),
    ("button_min_height", "widgets/_buttons.scss", r"%button_basic, & \{\n    min-height: ([^;]+);"),
    ("button_padding", "widgets/_buttons.scss", r"%button_basic, & \{.*?padding: ([^;]+);"),
    # window corner radius (CSS variable on :root)
    ("window_radius", "_common.scss", r"--window-radius: #\{(.+?)\};"),
    # window shadows, focused and unfocused (used for the store preview)
    ("window_shadow", "widgets/_window.scss", r"&\.csd \{\n    box-shadow: ([^;]+);"),
    ("window_backdrop_shadow", "widgets/_window.scss", r"&\.csd \{.*?&:backdrop \{.*?box-shadow: ([^;]+);"),
    # header bar: the padding of its content box
    ("headerbar_padding", "widgets/_header-bar.scss", r"> windowhandle > box \{\n    padding: ([^;]+);"),
    ("headerbar_spacing", "widgets/_header-bar.scss", r"> box\.start,\n    > box\.end \{\n      border-spacing: ([^;]+);"),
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
    ("tabbox_padding", "widgets/_tab-view.scss", r"tabbox \{\n    padding-bottom: ([^;]+);\n    padding-top: \1;"),
    # headings: .title-1 is the largest
    # the drag handle of bottom sheets (used for the resize handles)
    ("drag_handle_color", "widgets/_bottom-sheet.scss", r"drag-handle \{\n      background-color: ([^;]+);"),
    ("drag_handle_width", "widgets/_bottom-sheet.scss", r"drag-handle \{[^}]*?min-width: ([^;]+);"),
    ("drag_handle_height", "widgets/_bottom-sheet.scss", r"drag-handle \{[^}]*?min-height: ([^;]+);"),
    ("drag_handle_radius", "widgets/_bottom-sheet.scss", r"drag-handle \{[^}]*?border-radius: ([^;]+);"),
    ("title1_weight", "widgets/_labels.scss", r"^\.title-1 \{\n  font-weight: ([^;]+);"),
    # menu items
    ("menuitem_min_height", "widgets/_menus.scss", r"min-height: ([^;]+);\n[^\n]*\n    padding: 0 \$menu_padding;"),
    # check boxes: icon size, padding around it, and the check mark
    ("check_icon_size", "widgets/_checks.scss", r"^check,\nradio \{.*?-gtk-icon-size: ([^;]+);"),
    ("check_padding", "widgets/_checks.scss", r"^check,\nradio \{.*?\n  padding: ([^;]+);"),
    ("check_ring", "widgets/_checks.scss", r"^check,\nradio \{.*?box-shadow: (inset [^;]+);"),
    ("check_ring_hover", "widgets/_checks.scss", r"&:hover \{\n      box-shadow: (inset [^;]+);"),
    ("check_mark_path", "assets/check.svg", r'\sd="([^"]+)"'),
    # switches: track radius and padding, slider size and shadow
    ("switch_radius", "widgets/_switch.scss", r"^switch \{.*?border-radius: ([^;]+);"),
    ("switch_padding", "widgets/_switch.scss", r"^switch \{.*?\n  padding: ([^;]+);"),
    ("switch_slider_size", "widgets/_switch.scss", r"> slider \{\n    min-width: ([^;]+);"),
    ("switch_slider_shadow", "widgets/_switch.scss", r"> slider \{.*?box-shadow: ([^;]+);"),
    # scrollbars: the slider, and the thin overlay indicator when not hovered
    ("scrollbar_slider_width", "widgets/_scrolling.scss", r"\$_slider_width: ([^;]+);"),
    ("scrollbar_slider_min_length", "widgets/_scrolling.scss", r"\$_slider_min_length: ([^;]+);"),
    ("scrollbar_slider_radius", "widgets/_scrolling.scss", r"> slider \{.*?border-radius: ([^;]+);"),
    ("scrollbar_slider_color", "widgets/_scrolling.scss", r"> slider \{.*?transition: [^;]+;\n      background-color: ([^;]+);"),
    ("scrollbar_slider_hover_color", "widgets/_scrolling.scss", r"> slider \{.*?&:hover \{ background-color: ([^;]+);"),
    ("scrollbar_slider_active_color", "widgets/_scrolling.scss", r"> slider \{.*?&:active \{ background-color: ([^;]+);"),
    ("scrollbar_indicator_width", "widgets/_scrolling.scss", r"&:not\(\.hovering\) > range > trough > slider \{\n      min-width: ([^;]+);"),
    ("scrollbar_indicator_margin", "widgets/_scrolling.scss", r"&:not\(\.hovering\) > range > trough \{\n        margin-left: ([^;]+);"),
    # tooltips
    ("tooltip_bg_color", "widgets/_tooltip.scss", r"&\.background \{.*?background-color: ([^;]+);"),
    ("tooltip_border", "widgets/_tooltip.scss", r"&\.background \{.*?\n    border: ([^;]+);"),
    ("tooltip_fg_color", "widgets/_tooltip.scss", r"&\.background \{.*?\n    color: ([^;]+);"),
    ("tooltip_padding", "widgets/_tooltip.scss", r"^  padding: ([^;]+);"),
    ("tooltip_radius", "widgets/_tooltip.scss", r"^  border-radius: ([^;]+);"),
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
