# Home Manager module, extends Home Manager's programs.obsidian:
#
#   imports = [ obsidian-adwaita-theme.homeModules.default ];
#   programs.obsidian = {
#     enable = true;
#     adwaita.enable = true;        # install and select the Adwaita theme
#     roundedCorners.enable = true; # transparent window + rounded corners
#   };
self:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.obsidian;
  inherit (pkgs.stdenv.hostPlatform) system;

  # Obsidian's vault window already defaults to a transparent background
  # color, but isn't created as a transparent window, and later sets the
  # theme's color as background. Two small edits, the same way nixpkgs patches
  # app.asar; the build fails if Obsidian changed that code.
  transparentObsidian =
    obsidian:
    obsidian.overrideAttrs (old: {
      preInstall = (old.preInstall or "") + ''
        asar extract resources/obsidian.asar obsidian-src
        sed -E -i 's/backgroundColor:[A-Za-z_$][A-Za-z0-9_$]*\|\|"#00000000"/transparent:!0,backgroundColor:"#00000000"/' \
          obsidian-src/main.js
        if ! grep -q 'transparent:!0,backgroundColor:"#00000000"' obsidian-src/main.js; then
          echo "roundedCorners: Obsidian ${old.version} changed its window code, the patch doesn't apply" >&2
          exit 1
        fi
        substituteInPlace obsidian-src/main.js \
          --replace-fail 'setBackgroundColor(/^#[0-9a-f]{6}$/i.test(' 'setBackgroundColor(!1&&/^#[0-9a-f]{6}$/i.test(' 
        asar pack obsidian-src resources/obsidian.asar
      '';
    });
  theme = self.packages.${system}.theme;
in
{
  options.programs.obsidian = {
    adwaita.enable = lib.mkEnableOption "the Adwaita theme in all vaults";

    roundedCorners.enable = lib.mkEnableOption ''
      rounded window corners: patches Obsidian to use a transparent window and
      adds a CSS snippet with libadwaita's window radius. Linux only. Turn off
      Obsidian's automatic updates, an updated app would replace the patch
    '';
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.adwaita.enable {
      programs.obsidian.defaultSettings.themes = [
        {
          pkg = theme;
          enable = true;
        }
      ];
    })

    (lib.mkIf cfg.roundedCorners.enable {
      assertions = [
        {
          assertion = pkgs.stdenv.hostPlatform.isLinux;
          message = "programs.obsidian.roundedCorners is only supported on Linux.";
        }
      ];
      programs.obsidian.package = lib.mkDefault (transparentObsidian pkgs.obsidian);
      programs.obsidian.defaultSettings.cssSnippets = [
        {
          name = "adwaita-rounded-corners";
          source = "${theme.snippet}/adwaita-rounded-corners.css";
        }
      ];
    })
  ];
}
