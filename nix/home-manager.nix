# Home Manager module, extends Home Manager's programs.obsidian:
#
#   imports = [ obsidian-adwaita-theme.homeModules.default ];
#   programs.obsidian = {
#     enable = true;
#     adwaita.enable = true;         # install and select the Adwaita theme
#     roundedCorners.enable = true;  # transparent window + rounded corners
#   };
#
# roundedCorners patches Obsidian (nix/transparent-obsidian.nix). Turn off
# Obsidian's automatic updates, an updated app would replace the patch.
self:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.obsidian;
  theme = self.packages.${pkgs.stdenv.hostPlatform.system}.theme;
in
{
  options.programs.obsidian = {
    adwaita.enable = lib.mkEnableOption "the Adwaita theme in all vaults";

    roundedCorners.enable = lib.mkEnableOption ''
      rounded window corners: patches Obsidian to use a transparent window and
      adds a CSS snippet with libadwaita's window radius'';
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
      programs.obsidian.package = lib.mkDefault (pkgs.callPackage ./transparent-obsidian.nix { });
      programs.obsidian.defaultSettings.cssSnippets = [
        {
          name = "adwaita-rounded-corners";
          source = "${theme.snippet}/adwaita-rounded-corners.css";
        }
      ];
    })
  ];
}
