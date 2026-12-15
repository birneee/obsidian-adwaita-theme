# Install with NixOS / Home Manager

Everything in one place: the theme, rounded window corners (a small patch to Obsidian) and the [GNOME Integration](https://github.com/birneee/obsidian-gnome-integration) plugin for the desktop's accent color and window button layout. It builds on Home Manager's `programs.obsidian`.

Add both flakes to your `flake.nix`:

```nix
{
  inputs = {
    obsidian-adwaita-theme.url = "github:birneee/obsidian-adwaita-theme";
    obsidian-adwaita-theme.inputs.nixpkgs.follows = "nixpkgs";
    obsidian-gnome-integration.url = "github:birneee/obsidian-gnome-integration";
    obsidian-gnome-integration.inputs.nixpkgs.follows = "nixpkgs";
    # the theme's demo uses the plugin too: one version for both
    obsidian-adwaita-theme.inputs.obsidian-gnome-integration.follows = "obsidian-gnome-integration";
  };
}
```

In your Home Manager configuration (pass `inputs` with `extraSpecialArgs`, or `home-manager.extraSpecialArgs` on NixOS):

```nix
{ inputs, pkgs, ... }:
{
  imports = [ inputs.obsidian-adwaita-theme.homeModules.default ];

  programs.obsidian = {
    enable = true;
    adwaita.enable = true; # install and select the theme in the vaults below
    roundedCorners.enable = true; # patch Obsidian for a transparent window
    defaultSettings.communityPlugins = [
      inputs.obsidian-gnome-integration.packages.${pkgs.stdenv.hostPlatform.system}.default
      # optional: the theme's options in Obsidian's settings
      inputs.obsidian-adwaita-theme.packages.${pkgs.stdenv.hostPlatform.system}.style-settings
    ];
    # Home Manager only sets up the vaults listed here (path relative to your home)
    vaults.notes.target = "Notes";
  };
}
```

Obsidian is unfree: allow it, e.g. with `nixpkgs.config.allowUnfree = true` (or `allowUnfreePredicate`).

Notes:

- `roundedCorners` changes two lines in Obsidian's `main.js` (`nix/transparent-obsidian.nix`); the build fails if a new Obsidian version changed that code. Turn off Obsidian's automatic updates, an updated app would replace the patch.
- Home Manager writes the theme, snippet and plugin settings when the vault is created; settings you change in Obsidian later stay yours.
- [Style Settings](https://github.com/mgmeyers/obsidian-style-settings) isn't in nixpkgs; the theme's flake packages it (`style-settings`, from its GitHub release) for the [options](options.md).
