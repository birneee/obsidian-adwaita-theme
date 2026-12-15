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

Top: Obsidian's default theme, bottom: Adwaita. All images are taken in a real Obsidian by `make screenshots` and published to the [`media` branch](https://github.com/birneee/obsidian-adwaita-theme/tree/media) by CI.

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

With any of the ways below, also install the [GNOME Integration](https://github.com/birneee/obsidian-gnome-integration) plugin (recommended), so the theme follows your desktop's accent color and window buttons.

### Obsidian Community Theme Store

1. In Obsidian go to `Settings >  Options > Appearance > Themes > Manage` search for `Adwaita`
2. Click `Install and use`

### Automatic

1. In a clone of this repository run `make install OBSIDIAN_HOME=<path to your vault>`
2. In Obsidian go to `Settings > Options > Appearance > Themes` and select the `Adwaita` theme

### Manual

1. create a `.obsidian/themes/Adwaita` directory in your Obsidian vault
2. Copy `theme.css` and `manifest.json` to the created `Adwaita` folder
3. In Obsidian go to `Settings > Options > Appearance > Themes` and select the `Adwaita` theme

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

## Contribution

Feel free to create issues and pull requests. [CONTRIBUTING.md](CONTRIBUTING.md) explains how to build, test and try the theme (`nix run .#demo`).
