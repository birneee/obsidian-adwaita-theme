# Changelog

## Unreleased

- **Header bar like GNOME apps** (Text Editor, Files): it shows the note's
  title and folder, and the window can be dragged by it. The tabs move to a
  tab bar below, like AdwTabBar.
- **The tab bar is hidden with a single tab**, like libadwaita's default
  (#23). A pane without tab bar is closed with "Close all" in its tab list.
  The option **Show a single tab** brings it back.
- **Adwaita icons for the view actions**: reading view and editing view.

## 1.0.0

A big update: a new layout like current GNOME apps, colors and icons from
libadwaita, fewer options, and tooling that keeps the theme up to date.

Requires Obsidian 1.13 or newer.

### New look

- **Colored sidebar, header bar blends into the content**, like GNOME apps with
  a split view (Files, Settings).
- **Back/forward buttons in the header bar**, next to the tabs, with the Adwaita
  `go-previous` / `go-next` icons.
- **Colors and sizes from libadwaita 1.10**, generated from the libadwaita
  sources instead of hand-copied: the slightly bluish greys of libadwaita
  1.7+, sidebar and accent colors (#18), radii, spacings and the hover,
  pressed and selected states. Compared pixel by pixel with GNOME Text Editor.
- **Context menus like libadwaita popover menus** (15px radius, more
  spacing, neutral hover). With native menus enabled you get the system menus as before.
- **More Adwaita icons**: search, files, bookmarks, more options, new note,
  new folder, sort; better-fitting icons for the tab list and search.
- **Window buttons** like libadwaita: spacing, colors for hover and pressed;
  with the GNOME Integration plugin hidden, ordered and **on the left** like
  GNOME's button layout (#13, thanks to @7system7 for PR #28).
- **Unfocused windows** dim the whole header bar like libadwaita: tabs,
  buttons and icons fade together.
- **Accent color**: libadwaita's blue instead of Obsidian's purple; an accent
  color set in Obsidian still wins.
- **[GNOME Integration](https://github.com/birneee/obsidian-gnome-integration)
  plugin support**: with the plugin, the theme follows the desktop's accent
  color and window button layout, also when you change them.
- **Check boxes and switches** like libadwaita: rounded check boxes with an
  inset ring and libadwaita's check mark, switches with a round slider.
- **Scrollbars and tooltips** like libadwaita: thin overlay scrollbars that
  widen on hover, dark translucent tooltips.
- **Status bar** without a box, dimmed like a GNOME label, in the corner of
  the content also with the right sidebar open.
- **Tabs** like AdwTabBar: libadwaita's height and 9px radius, hover, pressed
  and selected colors; the title stays in place on hover, no separators next
  to the selected and the hovered tab.
- **Resize handles** between stacked sidebar panes like libadwaita's drag
  handle.
- **New theme store preview and README** with GNOME's wallpaper.
- **Settings window**: navigation with the sidebar color.
- **Vault switcher** at the bottom of the sidebar blends into the sidebar.
- **Fonts follow your desktop**: Adwaita Sans and Adwaita Mono on GNOME 48+,
  Cantarell before, in GNOME's default size (#26, thanks to @salarua for
  PR #25).

### Fixes

- **Tab radius** (#9): the fix from PR #24 was only in the SCSS, the released
  `theme.css` still had 4px. Now 9px, like libadwaita 1.10.
- **Obsidian 1.14+**: centered view header title, new modal close button
  (thanks to @nemofq for PR #29).

### Breaking changes: Style Settings

Many options of the previous version were removed to keep the theme
maintainable and every remaining option tested. If you miss one, please
[open an issue](https://github.com/birneee/obsidian-adwaita-theme/issues).

- The five **Always / Linux only / Never** options (window buttons, tabs,
  colors, font, icons) are replaced by one toggle, **Apply on all
  platforms** (default: off = Linux only).
  - If you had _Always_: enable **Apply on all platforms**.
  - If you had _Never_ for a part on Linux: that part is now always on. The
    theme is meant to be used as a whole.
- **Window button scale** and **right margin** were removed. Zoom the window
  instead (`Ctrl +` / `Ctrl -`).
- The options to **hide window buttons** or put them **on the left** were
  removed: install the GNOME Integration plugin, it follows GNOME's button
  layout.
- The **font** option was removed: the theme uses your desktop font.
- The colored header bar and **short tabs** were removed: one layout, like
  current GNOME apps.
- Old values are ignored, nothing breaks.

### NixOS / Home Manager

- **Home Manager module** (`homeModules.default`), extends
  `programs.obsidian`: `adwaita.enable` installs and selects the theme,
  `roundedCorners.enable` patches Obsidian for a transparent window and adds a
  CSS snippet with libadwaita's window radius (Linux). Complete setup with the GNOME
  Integration plugin: `docs/nix.md`.

### For contributors

- **`make demo`** (or `nix run .#demo`, also without a clone): Obsidian with
  the theme, rounded corners and a `Showcase` note with every element of a
  note, with its own settings. Reloads `theme.css` on change, no install
  needed to try the theme. `make demo-nested`: the same in a GNOME Shell in a
  window.
- Built with **make**: a `Makefile` with real dependencies, so only what
  changed is rebuilt. `nix develop` provides all tools; the Nix packages,
  `nix flake check` and CI run the same targets. `nix flake check` builds
  `theme.css`, checks it is up to date and lints (stylelint, prettier,
  shellcheck, nixfmt).
- Colors, sizes and icons are generated from the libadwaita /
  adwaita-icon-theme versions pinned in `flake.lock`:
  `nix flake update && make generate`. No hand-copied numbers or colors in
  `src/theme.scss`. A monthly job updates `flake.lock` (libadwaita, icons,
  Obsidian) and opens a pull request with the checks and the screenshot diff.
- Built with **Dart Sass** instead of the deprecated sassc/LibSass.
- `make screenshots`: screenshots in a real Obsidian (light and dark: overview,
  collapsed sidebar, window buttons left, split side by
  side and stacked, no open document, context menu), README images and
  animation filmstrips. Rendering is deterministic, animations are captured
  at fixed times independent of CPU speed.
- `make visual-diff [BASE=…]`: before/after/diff report, every changed pixel
  counts. `make obsidian-compat VERSION=…`: test against another Obsidian
  version. Both started by hand, also in GitHub Actions.
- `make gnome-screenshots`: window screenshots in a headless GNOME Shell with
  the real compositor (rounded corners, focused and unfocused windows next to
  GNOME Text Editor). `make nixos-test`: NixOS VM with a full GNOME session
  and the Home Manager module (needs KVM, by hand only).
- Screenshots and clips are build artifacts; CI publishes the README images
  to the `media` branch.
- `docs/options.md` is generated from the Style Settings in `src/theme.scss`.
- `CONTRIBUTING.md` with how to build and test and the guidelines, issue and
  pull request templates.
- `.envrc` for direnv (thanks to @ValynTyler for PR #22).
