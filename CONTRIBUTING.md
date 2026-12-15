# Contributing

## Build and test

Everything runs through the `Makefile`, which only rebuilds what changed. [Nix](https://nixos.org/) provides the tools at the same versions as CI: `nix develop` opens a shell with all of them, Obsidian and the pinned upstream sources. The Nix packages, checks and CI run the same `make` targets.

- `nix run .#demo` (or `make demo`) opens Obsidian with the theme, rounded corners, the [GNOME Integration](https://github.com/birneee/obsidian-gnome-integration) plugin (your desktop's accent color), [Style Settings](https://github.com/mgmeyers/obsidian-style-settings) (the [options](docs/options.md)) and the `Showcase` note, which shows every element of a note at a glance, right on your desktop with its own settings: try the theme without installing it. Changes to `theme.css` (run `make`) are reloaded right away. Works without a clone, too: `nix run github:birneee/obsidian-adwaita-theme#demo`.
- `make demo-nested` (`nix run .#demo -- demo-nested`) runs the same in a GNOME Shell in a window, to try other GNOME settings or without a GNOME desktop.
- `make` rebuilds `theme.css` and the snippet from `src/`, and `docs/options.md` from the Style Settings in `src/theme.scss`
- `make check` (`nix flake check`) runs all CI checks, `make lint` and `make fmt` lint and format
- `make generate` regenerates the colors, sizes and icons in `generated/` from the libadwaita and adwaita-icon-theme versions pinned in `flake.lock`. To follow upstream, run `nix flake update` first. A GitHub Actions job does this once a month and opens a pull request with the checks and the screenshot diff.
- Everything that produces files is also a Nix package: `nix build .#theme`, `.#generated`, `.#screenshots`, `.#gnome-screenshots`, `.#nixos-test`.
- `make screenshots` takes the screenshots, comparison images and animation clips in a real Obsidian with the test vault from `tests/vault/`. They are not committed. CI publishes the few images the README shows to the `media` branch on every change on `main`; all variants, the animation filmstrips and clips are for tests and local development (and the `screenshots` artifact of a manual CI run). Only `generated/theme-store-preview.png` is committed, because the Obsidian theme store loads it from the repository: commit it when it changes, `make check-preview` tells you.
- Animations are also checked frame by frame: the screenshots include filmstrips of collapsing and expanding the sidebar. All animations are paused and seeked to fixed times (every 35 ms), so the frames don't depend on CPU speed and `make visual-diff` compares them like any other screenshot.
- `make visual-diff [BASE=main]` screenshots the `theme.css` of a base revision and of your working tree and writes a before/after/diff report to `build/visual-diff/index.html`
- `make obsidian-compat VERSION=1.16.0` tests the theme with another Obsidian version: screenshot diff against the pinned Obsidian and a list of theme selectors that stopped matching. Started by hand, also in GitHub Actions (Run workflow → `obsidian_version`). Updating the pinned Obsidian: `nix flake update`.
- `make gnome-screenshots` runs a headless GNOME Shell (no GPU needed) and takes window screenshots with the real compositor: rounded corners with the patched Obsidian, and Obsidian next to GNOME Text Editor, each once focused and once unfocused (`build/gnome-screenshots/`). Part of the manual `screenshots` CI run.
- `make nixos-test` boots a NixOS VM with a full GNOME session and the Home Manager module, and takes the same screenshots (`result/`). It needs KVM, so it only runs by hand (also in GitHub Actions: Run workflow → `nixos_test`).

Without Nix, install the tools listed in `flake.nix` (`tools`) and run `make`. It uses the committed `generated/`, only `make generate` needs Nix.

## Release

1. Set the version in `manifest.json` and add its section to `CHANGELOG.md`.
2. Actions → Release → Run workflow on `main` with that version. It runs all checks and `make check-preview`, then tags the version and publishes `theme.css` and `manifest.json` with the changelog section as release notes. Nothing is tagged if a check fails.

## Guidelines

- **No magic numbers.** Colors, radii, spacings and icons come from the libadwaita and adwaita-icon-theme sources (`make generate` writes them to `generated/`). Derive everything else from those values in Sass, with a comment how. If a value is missing, extend the generator in `scripts/` instead of copying it by hand.
- **Linux only by default.** Put rules inside `@include adwaita { ... }`, so they apply on Linux, or everywhere with "Apply on all platforms".
- **Few options.** Follow GNOME's defaults; add a Style Settings option only when there is no good default.
- **Lint must pass:** `make lint` (`make fmt` fixes most of it). CI runs `make check`.
- **Commit `theme.css`** together with the SCSS changes, Obsidian loads it from the repository.
- **Check visual changes** with `make visual-diff` and in `make demo`. Add new elements to `tests/vault/Showcase.md`.
- Keep it small and readable: prefer removing code over adding options or special cases.
