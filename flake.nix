{
  description = "Obsidian theme in the style of GNOME Adwaita";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f system nixpkgs.legacyPackages.${system});

      manifest = builtins.fromJSON (builtins.readFile ./manifest.json);
    in
    {
      packages = forAllSystems (
        system: pkgs: {
          # theme.css + manifest.json, i.e. what Obsidian installs.
          theme = pkgs.stdenvNoCC.mkDerivation {
            pname = "obsidian-adwaita-theme";
            inherit (manifest) version;
            src = pkgs.lib.fileset.toSource {
              root = ./.;
              fileset = pkgs.lib.fileset.unions [
                (pkgs.lib.fileset.fileFilter (f: pkgs.lib.hasSuffix ".scss" f.name) ./src)
                ./generated/_adw_icons.scss
                ./scripts/build-css.sh
                ./manifest.json
              ];
            };
            nativeBuildInputs = [ pkgs.sassc ];
            buildPhase = ''
              runHook preBuild
              bash scripts/build-css.sh theme.css
              runHook postBuild
            '';
            installPhase = ''
              runHook preInstall
              install -Dm644 -t $out theme.css manifest.json
              runHook postInstall
            '';
          };
          default = self.packages.${system}.theme;
        }
      );

      apps = forAllSystems (
        system: pkgs: {
          # Rebuild theme.css in the working tree: `nix run .#update-css`
          update-css = {
            type = "app";
            program = pkgs.lib.getExe (
              pkgs.writeShellApplication {
                name = "update-css";
                runtimeInputs = [
                  pkgs.sassc
                  pkgs.git
                ];
                text = ''
                  cd "$(git rev-parse --show-toplevel)"
                  bash scripts/build-css.sh theme.css
                  echo "updated theme.css"
                '';
              }
            );
          };
        }
      );

      checks = forAllSystems (
        system: pkgs: {
          # The committed theme.css must be exactly what the SCSS compiles to.
          # Obsidian loads theme.css straight from the repository.
          theme-css-up-to-date = pkgs.runCommand "theme-css-up-to-date" { } ''
            if ! diff -u ${./theme.css} ${self.packages.${system}.theme}/theme.css; then
              echo >&2
              echo "theme.css is out of date with src/." >&2
              echo "Run 'just css' or 'nix run .#update-css' and commit the result." >&2
              exit 1
            fi
            touch $out
          '';

          manifest = pkgs.runCommand "manifest" { nativeBuildInputs = [ pkgs.jq ]; } ''
            jq -e '
              (.name | type == "string" and length > 0)
              and (.author | type == "string" and length > 0)
              and (.version | test("^[0-9]+\\.[0-9]+\\.[0-9]+$"))
              and (.minAppVersion | test("^[0-9]+\\.[0-9]+\\.[0-9]+$"))
            ' ${./manifest.json} >/dev/null || {
              echo "manifest.json: name/author missing or version/minAppVersion not x.y.z" >&2
              exit 1
            }
            touch $out
          '';
        }
      );

      devShells = forAllSystems (
        system: pkgs: {
          default = pkgs.mkShell {
            packages = with pkgs; [
              just
              watchexec
              sassc
              jq
            ];
          };
        }
      );
    };
}
