<img alt="Adwaita: Obsidian theme in the style of GNOME" src="https://raw.githubusercontent.com/birneee/obsidian-adwaita-theme/media/screenshots/banner.png">

An [Obsidian](https://obsidian.md/) theme in the style of [GNOME](https://www.gnome.org/) [Adwaita](<https://en.wikipedia.org/wiki/Adwaita_(design_language)>): it makes Obsidian look like a native GNOME app, on [Fedora](https://fedoraproject.org/), [Ubuntu](https://ubuntu.com/) or any other GNOME desktop. Colors, sizes and icons come straight from the libadwaita sources.

<p>
  <img alt="Light" src="https://raw.githubusercontent.com/birneee/obsidian-adwaita-theme/media/screenshots/overview-light.png" width="49%">
  <img alt="Dark" src="https://raw.githubusercontent.com/birneee/obsidian-adwaita-theme/media/screenshots/overview-dark.png" width="49%">
</p>

## Features

- **Layout like GNOME apps:** a colored sidebar, the header bar blends into the content, back and forward in the header bar
- **Like libadwaita:** window buttons, tabs, menus, check boxes, switches, scrollbars and tooltips
- **Adwaita icons**, and the fonts of your desktop
- **Light and dark**, following Obsidian's color scheme setting
- **Accent color:** libadwaita's blue, the accent color set in Obsidian, or with the [GNOME Integration](https://github.com/birneee/obsidian-gnome-integration) plugin the desktop's
- **Window buttons like your desktop** (which ones, and on which side) with the [GNOME Integration](https://github.com/birneee/obsidian-gnome-integration) plugin
- **Rounded window corners** with the [Home Manager module](docs/nix.md)

### Compared with Obsidian's default theme

Top: Obsidian's default theme, bottom: Adwaita. All images are taken in a real Obsidian by `just screenshots` and published to the [`media` branch](https://github.com/birneee/obsidian-adwaita-theme/tree/media) by CI.

#### Window buttons

<img alt="Window buttons" src="https://raw.githubusercontent.com/birneee/obsidian-adwaita-theme/media/screenshots/compare-window-buttons.png">

#### Tabs

<img alt="Tabs" src="https://raw.githubusercontent.com/birneee/obsidian-adwaita-theme/media/screenshots/compare-tabs.png">

#### Icons

<img alt="Icons" src="https://raw.githubusercontent.com/birneee/obsidian-adwaita-theme/media/screenshots/compare-icons.png">

#### Colors

<img alt="Colors" src="https://raw.githubusercontent.com/birneee/obsidian-adwaita-theme/media/screenshots/compare-color.png">

#### Font

<img alt="Font" src="https://raw.githubusercontent.com/birneee/obsidian-adwaita-theme/media/screenshots/compare-font.png">

## Supported plugins

- [GNOME Integration](https://github.com/birneee/obsidian-gnome-integration) (recommended): follows the desktop's accent color and window button layout, also when you change them
- [Style Settings](https://github.com/mgmeyers/obsidian-style-settings): the theme's [options](docs/options.md)

## Installation

### Obsidian Community Theme Store

1. In Obsidian go to `Settings >  Options > Appearance > Themes > Manage` search for `Adwaita`
2. Click `Install and use`
3. Recommended: install the [GNOME Integration](https://github.com/birneee/obsidian-gnome-integration) plugin, so the theme follows your desktop's accent color and window buttons

### Automatic

1. Install [just](https://github.com/casey/just)
2. Set `OBSIDIAN_HOME` environment variable to your vault path
3. run `just install`
4. In Obsidian go to `Settings > Options > Appearance > Themes` and select the `Adwaita` theme
5. Recommended: install the [GNOME Integration](https://github.com/birneee/obsidian-gnome-integration) plugin, so the theme follows your desktop's accent color and window buttons

### Manual

1. create a `.obsidian/themes/Adwaita` directory in your Obsidian vault
2. Copy `theme.css` and `manifest.json` to the created `Adwaita` folder
3. In Obsidian go to `Settings > Options > Appearance > Themes` and select the `Adwaita` theme
4. Recommended: install the [GNOME Integration](https://github.com/birneee/obsidian-gnome-integration) plugin, so the theme follows your desktop's accent color and window buttons

### Nix / Home Manager

[docs/nix.md](docs/nix.md) shows the complete setup: theme, rounded corners and the GNOME Integration plugin. In short, the flake has a Home Manager module that extends Home Manager's `programs.obsidian`:

```nix
{
  inputs.obsidian-adwaita-theme.url = "github:birneee/obsidian-adwaita-theme";

  # in your Home Manager configuration
  imports = [ inputs.obsidian-adwaita-theme.homeModules.default ];
  programs.obsidian = {
    enable = true;
    adwaita.enable = true; # install and select the theme in the vaults below
    roundedCorners.enable = true; # optional
    vaults.notes.target = "Notes"; # Home Manager only sets up listed vaults
  };
}
```

`roundedCorners` patches Obsidian to create a transparent window (`nix/transparent-obsidian.nix`, two edits) and adds the CSS snippet `snippets/adwaita-rounded-corners.css` with libadwaita's window radius. Turn off Obsidian's automatic updates, an updated app would replace the patch. Without Nix, the snippet works with any Obsidian that has a transparent window, or use the [Rounded Window Corners](https://extensions.gnome.org/extension/5237/rounded-window-corners/) GNOME extension.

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

## Contribution

Feel free to create Issues and Pull Requests.
