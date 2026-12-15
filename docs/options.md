# Options

The theme works without any setup. With the [Style Settings](https://github.com/mgmeyers/obsidian-style-settings) plugin you can adjust it under `Settings > Community Plugins > Style Settings > Adwaita`:

- **Apply on all platforms:** by default the Adwaita style is only applied on Linux, so a vault synced to Windows or macOS keeps the native look there.
- **Classic header bar:** color the header bar instead of the sidebar, like the theme did before version 1.0.
- **Window buttons on the left** and **hide minimize / maximize / close button:** match your GNOME window button layout (`gsettings get org.gnome.desktop.wm.preferences button-layout`). Themes can't read the GNOME setting; the [GNOME Integration](https://github.com/birneee/obsidian-gnome-integration) plugin does it automatically.
- **Tabs: Short**

Not options, because they follow your desktop or Obsidian:

- **Fonts** follow your desktop settings (Adwaita Sans and Adwaita Mono on GNOME 48+, Cantarell before). Fonts set in Obsidian win.
- **Accent color:** libadwaita's blue, or the accent color set in Obsidian, or with the GNOME Integration plugin the desktop's.
- **Size:** to make the window buttons bigger or smaller, zoom the whole window (`Ctrl +` / `Ctrl -`).
