# Obsidian Adwaita Theme

This is an [Obisidian](https://obsidian.md/) theme in the style of [Gnome](https://www.gnome.org/) [Adwaita](<https://en.wikipedia.org/wiki/Adwaita_(design_language)>). The goal of this project is to make Obsidian look more native on Gnome Desktop Environments like on [Ubuntu](https://ubuntu.com/) or [Fedora](https://getfedora.org/).

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/birneee/obsidian-adwaita-theme/media/screenshots/overview-dark.png">
  <img alt="Obsidian with the Adwaita theme" src="https://raw.githubusercontent.com/birneee/obsidian-adwaita-theme/media/screenshots/overview-light.png">
</picture>

## Features

Top: Obsidian's default theme. Bottom: Adwaita. All images are generated from a real Obsidian by `just screenshots` and published to the [`media` branch](https://github.com/birneee/obsidian-adwaita-theme/tree/media) by CI.

<table>
<tr>
<td>

### Window Buttons

<img src="https://raw.githubusercontent.com/birneee/obsidian-adwaita-theme/media/screenshots/compare-window-buttons.png">

### Tabs

<img src="https://raw.githubusercontent.com/birneee/obsidian-adwaita-theme/media/screenshots/compare-tabs.png">

### Icons

<img src="https://raw.githubusercontent.com/birneee/obsidian-adwaita-theme/media/screenshots/compare-icons.png">

### Dark and Light Theme

Change under `Settings > Options > Appearance > Base color scheme`.

</td>
<td>

### Colors

<img src="https://raw.githubusercontent.com/birneee/obsidian-adwaita-theme/media/screenshots/compare-color.png">

### Font

<img src="https://raw.githubusercontent.com/birneee/obsidian-adwaita-theme/media/screenshots/compare-font.png">

### Home Manager

The flake has a Home Manager module that extends Home Manager's `programs.obsidian`:

```nix
{
  inputs.obsidian-adwaita-theme.url = "github:birneee/obsidian-adwaita-theme";

  # in your Home Manager configuration
  imports = [ inputs.obsidian-adwaita-theme.homeModules.default ];
  programs.obsidian = {
    enable = true;
    adwaita.enable = true; # install and select the theme in all vaults
    roundedCorners.enable = true; # optional, Linux only
    vaults.notes.target = "Notes";
  };
}
```

`roundedCorners` patches Obsidian to create a transparent window (`nix/transparent-obsidian.nix`, two edits) and adds the CSS snippet `snippets/adwaita-rounded-corners.css` with libadwaita's window radius. Turn off Obsidian's automatic updates, an updated app would replace the patch. Without Nix the snippet works with any Obsidian that has a transparent window.

## Supported Plugins

- [Style Settings](https://github.com/mgmeyers/obsidian-style-settings): theme options, see [Style Settings](#style-settings).
- [GNOME Integration](https://github.com/birneee/obsidian-gnome-integration): the desktop's accent color and window button layout (side, which buttons), also when you change them. Without it the theme uses libadwaita's blue (or the accent color set in Obsidian) and the window button options in Style Settings.

### Rounded Window Corners

With Nix: `roundedCorners` in the [Home Manager module](#home-manager). Otherwise use the [Rounded Window Corners](https://extensions.gnome.org/extension/5237/rounded-window-corners/) GNOME extension.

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
- `just screenshots` (or `nix run .#screenshots`) takes the screenshots, comparison images and animation clips in a real Obsidian with the test vault from `tests/vault/`. They are not committed. CI publishes the few images the README shows to the `media` branch on every change on `main`; all variants, the animation filmstrips and clips are for tests and local development (and the `screenshots` artifact of a manual CI run). Only `generated/theme-store-preview.png` is committed, because the Obsidian theme store loads it from the repository.
- Animations are also checked frame by frame: the screenshots include filmstrips of collapsing and expanding the sidebar. All animations are paused and seeked to fixed times (every 35 ms), so the frames don't depend on CPU speed and `just visual-diff` compares them like any other screenshot.
- `just obsidian-compat <version>` (or `nix run .#obsidian-compat -- 1.16.0`) tests the theme with another Obsidian version: screenshot diff against the pinned Obsidian and a list of theme selectors that stopped matching. Started by hand, also in GitHub Actions (Run workflow → `obsidian_version`). Updating the pinned Obsidian: `nix flake update`.
- `just gnome-screenshots` (or `nix run .#gnome-screenshots`) runs a headless GNOME Shell (no GPU needed) and takes window screenshots with the real compositor: rounded corners with the patched Obsidian, and Obsidian next to GNOME Text Editor, each once focused and once unfocused (`build/gnome-screenshots/`). Part of the manual `screenshots` CI run.
- `just nixos-test` (or `nix build .#nixos-test -L`) boots a NixOS VM with a full GNOME session and the Home Manager module, and takes the same screenshots (`result/`). It needs KVM, so it only runs by hand (also in GitHub Actions: Run workflow → `nixos_test`).
- `just visual-diff [base]` (or `nix run .#visual-diff -- main`) screenshots the `theme.css` of a base revision and of your working tree and writes a before/after/diff report to `build/visual-diff/index.html`
- `just generate` (or `nix run .#update-generated`) regenerates the Adwaita colors and icons in `generated/` from the libadwaita and adwaita-icon-theme versions pinned in `flake.lock`. To follow upstream, run `nix flake update` first.

`theme.css` is committed because Obsidian loads it straight from the repository.
CI fails if it doesn't match `src/`, so always commit it together with SCSS changes.

Without Nix: install [just](https://github.com/casey/just) and [Dart Sass](https://sass-lang.com/dart-sass/), then run `just`.

## Style Settings

Requires the [Obsidian Style Settings Plugin](https://github.com/mgmeyers/obsidian-style-settings).
Adjust under `Settings > Community Plugins > Style Settings > Adwaita`.

- **Apply on all platforms:** by default the Adwaita style is only applied on Linux, so a vault synced to Windows or macOS keeps the native look there.
- **Window buttons on the left** and **hide minimize / maximize / close button:** match your GNOME window button layout (`gsettings get org.gnome.desktop.wm.preferences button-layout`). Themes can't read the GNOME setting; the [GNOME Integration](https://github.com/birneee/obsidian-gnome-integration) plugin does it automatically.
- **Tabs: Short**

Fonts follow your desktop settings (Adwaita Sans and Adwaita Mono on GNOME 48+, Cantarell before).
To make the window buttons bigger or smaller, zoom the whole window (`Ctrl +` / `Ctrl -`).

## Contribution

Feel free to create Issues and Pull Requests.
