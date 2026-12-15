# Obsidian Adwaita Theme

This is an [Obisidian](https://obsidian.md/) theme in the style of [Gnome](https://www.gnome.org/) [Adwaita](<https://en.wikipedia.org/wiki/Adwaita_(design_language)>). The goal of this project is to make Obsidian look more native on Gnome Desktop Environments like on [Ubuntu](https://ubuntu.com/) or [Fedora](https://getfedora.org/).

![](generated/theme-preview.png)

## Features

<table>
<tr>
<td>

### Window Buttons

<img src="generated/compare-window-buttons.png">

### Tabs

<img src="generated/compare-tabs.png">

### Icons

<img src="generated/compare-icons.png">

### Dark and Light Theme

Change under `Settings > Options > Appearance > Base color scheme`.

</td>
<td>

### Colors

<img src="generated/compare-color.png">

### Font

<img src="generated/compare-font.png">

### Style Settings Plugin Support

For customization see [Style Settings](#style-settings).

### TBD Rounded Window Corners

As a workaround use the [Rounded Window Corners](https://extensions.gnome.org/extension/5237/rounded-window-corners/) Gnome Extension.

</td>
</tr>
</table>

## Installation

### Obsidian Community Theme Store

1. In Obsidian go to `Settings >  Options > Appearance > Themes > Manage` search for `Adwaita`
2. Click `Install and use`
3. Optionally install the [Obsidian Style Settings Plugin](https://github.com/mgmeyers/obsidian-style-settings) for customization. Adjust under `Settings > Community Plugins > Style Settings > Adwaita`

### Automatic

1. Install [just](https://github.com/casey/just)
2. Set `OBSIDIAN_HOME` environment variable to your vault path
3. run `just install`
4. In Obsidian go to `Settings > Options > Appearance > Themes` and select the `Adwaita` theme
5. Optionally install the [Obsidian Style Settings Plugin](https://github.com/mgmeyers/obsidian-style-settings) for customization. Adjust under `Settings > Community Plugins > Style Settings > Adwaita`

### Manual

1. create a `.obsidian/themes/Adwaita` directory in your Obsidian vault
2. Copy `theme.css` and `manifest.json` to the created `Adwaita` folder
3. In Obsidian go to `Settings > Options > Appearance > Themes` and select the `Adwaita` theme
4. Optionally install the [Obsidian Style Settings Plugin](https://github.com/mgmeyers/obsidian-style-settings) for customization. Adjust under `Settings > Community Plugins > Style Settings > Adwaita`

## Build

With [Nix](https://nixos.org/) (same tools and versions as CI):

- `nix develop` opens a shell with all tools
- `just css` (or `nix run .#update-css`) rebuilds `theme.css` from `src/`
- `just check` (or `nix flake check`) runs all CI checks locally
- `just generate` (or `nix run .#update-generated`) regenerates the Adwaita colors and icons in `generated/` from the libadwaita and adwaita-icon-theme versions pinned in `flake.lock`. To follow upstream, run `nix flake update` first.

`theme.css` is committed because Obsidian loads it straight from the repository.
CI fails if it doesn't match `src/`, so always commit it together with SCSS changes.

Without Nix: install [just](https://github.com/casey/just) and [sassc](https://github.com/sass/sassc), then run `just`.

## Style Settings

Requires the [Obsidian Style Settings Plugin](https://github.com/mgmeyers/obsidian-style-settings).
Adjust under `Settings > Community Plugins > Style Settings > Adwaita`.

- **Apply on all platforms:** by default the Adwaita style is only applied on Linux, so a vault synced to Windows or macOS keeps the native look there.
- **Window buttons on the left** and **hide minimize / maximize / close button:** match your GNOME window button layout (`gsettings get org.gnome.desktop.wm.preferences button-layout`). The theme can't read the GNOME setting, so set it here.
- **Tabs: Short**

Fonts follow your desktop settings (Adwaita Sans and Adwaita Mono on GNOME 48+, Cantarell before).
To make the window buttons bigger or smaller, zoom the whole window (`Ctrl +` / `Ctrl -`).

## Contribution

Feel free to create Issues and Pull Requests.
