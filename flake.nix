{
  description = "Obsidian theme in the style of GNOME Adwaita";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  # only for the NixOS VM test (nix/nixos-test.nix)
  inputs.home-manager = {
    url = "github:nix-community/home-manager";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs =
    {
      self,
      nixpkgs,
      home-manager,
    }:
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
                (pkgs.lib.fileset.fileFilter (f: pkgs.lib.hasSuffix ".scss" f.name) ./generated)
                ./scripts/build-css.sh
                ./manifest.json
              ];
            };
            # out: theme.css + manifest.json (what Obsidian installs)
            # snippet: the rounded corners CSS snippet
            outputs = [
              "out"
              "snippet"
            ];
            nativeBuildInputs = [ pkgs.dart-sass ];
            buildPhase = ''
              runHook preBuild
              bash scripts/build-css.sh build
              runHook postBuild
            '';
            installPhase = ''
              runHook preInstall
              install -Dm644 -t $out build/theme.css manifest.json
              install -Dm644 -t $snippet build/snippets/adwaita-rounded-corners.css
              runHook postInstall
            '';
          };
          default = self.packages.${system}.theme;

          # NixOS VM test with GNOME, by hand only (needs KVM):
          # `nix build .#nixos-test -L`
          nixos-test = import ./nix/nixos-test.nix { inherit pkgs self home-manager; };

          # generated/*.scss from the libadwaita and adwaita-icon-theme sources
          # pinned in nixpkgs (flake.lock). Update upstream: `nix flake update`,
          # then `nix run .#update-generated`.
          generated =
            pkgs.runCommand "obsidian-adwaita-theme-generated"
              {
                nativeBuildInputs = [ pkgs.python3 ];
                passthru = {
                  libadwaitaVersion = pkgs.libadwaita.version;
                  iconThemeVersion = pkgs.adwaita-icon-theme.version;
                };
              }
              ''
                mkdir -p $out
                python3 ${./scripts/gen-adwaita-colors.py} \
                  ${pkgs.srcOnly pkgs.libadwaita} $out/_adwaita_colors.scss
                python3 ${./scripts/gen-adwaita-metrics.py} \
                  ${pkgs.srcOnly pkgs.libadwaita} $out/_adwaita_metrics.scss
                bash ${./scripts/gen-adwaita-icons.sh} \
                  ${pkgs.srcOnly pkgs.adwaita-icon-theme} ${./src/adwaita-icons.txt} $out/_adw_icons.scss
              '';

          # Node tools (prettier, stylelint, playwright-core) at the versions pinned in package-lock.json.
          # The same versions are used by `npm ci` outside of Nix.
          lint-tools = pkgs.buildNpmPackage {
            pname = "obsidian-adwaita-theme-lint-tools";
            version = "0";
            src = pkgs.lib.fileset.toSource {
              root = ./.;
              fileset = pkgs.lib.fileset.unions [
                ./package.json
                ./package-lock.json
              ];
            };
            npmDeps = pkgs.importNpmLock {
              package = pkgs.lib.importJSON ./package.json;
              packageLock = pkgs.lib.importJSON ./package-lock.json;
            };
            npmConfigHook = pkgs.importNpmLock.npmConfigHook;
            dontNpmBuild = true;
            nativeBuildInputs = [ pkgs.makeWrapper ];
            installPhase = ''
              runHook preInstall
              mkdir -p $out/bin
              cp -r node_modules $out/node_modules
              makeWrapper ${pkgs.lib.getExe pkgs.nodejs} $out/bin/prettier \
                --add-flags $out/node_modules/prettier/bin/prettier.cjs
              makeWrapper ${pkgs.lib.getExe pkgs.nodejs} $out/bin/stylelint \
                --add-flags $out/node_modules/stylelint/bin/stylelint.mjs
              runHook postInstall
            '';
          };
        }
      );

      # `nix fmt`
      formatter = forAllSystems (system: pkgs: pkgs.nixfmt-tree);

      apps = forAllSystems (
        system: pkgs:
        let
          # Obsidian is unfree, so it is the only package allowed to be.
          obsidian =
            (import nixpkgs {
              inherit system;
              config.allowUnfreePredicate = p: pkgs.lib.getName p == "obsidian";
            }).obsidian;
          # GNOME's default wallpaper (light and dark) for the store thumbnail
          # and the README banner, as JPEG (Chromium can't read JPEG XL)
          wallpaper = pkgs.runCommand "gnome-wallpaper" { nativeBuildInputs = [ pkgs.imagemagick ]; } ''
            mkdir $out
            for scheme in l:light d:dark; do
              magick ${pkgs.gnome-backgrounds}/share/backgrounds/gnome/adwaita-''${scheme%%:*}.jxl \
                -resize 1920x1080^ -quality 90 $out/''${scheme#*:}.jpg
            done
          '';
          fonts = pkgs.makeFontsConf {
            fontDirectories = [
              pkgs.adwaita-fonts
              pkgs.noto-fonts-color-emoji
            ];
          };
          # an app that runs `command` in Xvfb with Obsidian, fonts and node tools
          obsidianApp =
            {
              name,
              description,
              command,
            }:
            {
              type = "app";
              meta.description = description;
              program = pkgs.lib.getExe (
                pkgs.writeShellApplication {
                  inherit name;
                  runtimeInputs = [
                    pkgs.nodejs
                    pkgs.xvfb-run
                    pkgs.git
                    pkgs.ffmpeg-headless
                    pkgs.curl
                    pkgs.gnutar
                    pkgs.gzip
                  ];
                  text = ''
                    cd "$(git rev-parse --show-toplevel)"
                    export NODE_PATH=${self.packages.${system}.lint-tools}/node_modules
                    export FONTCONFIG_FILE=${fonts}
                    export OBSIDIAN=${pkgs.lib.getExe obsidian}
                    export WALLPAPER=${wallpaper}
                    xvfb-run -a -s "-screen 0 1400x900x24" ${command}
                  '';
                }
              );
            };
        in
        {
          # README screenshots in a real Obsidian: `nix run .#screenshots`
          # Obsidian is unfree, so it is the only package allowed to be.
          screenshots = obsidianApp {
            name = "screenshots";
            description = "Take README screenshots of the theme in Obsidian (Xvfb)";
            command = ''node scripts/screenshots.mjs --obsidian "$OBSIDIAN" "$@"'';
          };

          # Test the theme against another Obsidian version (started by hand):
          # `nix run .#obsidian-compat -- 1.16.0` → build/obsidian-compat/
          obsidian-compat = obsidianApp {
            name = "obsidian-compat";
            description = "Compare the theme in the pinned Obsidian with another Obsidian version";
            command = ''bash scripts/obsidian-compat.sh "$OBSIDIAN" "$@"'';
          };

          # Compare screenshots of a base revision's theme.css with the working
          # tree: `nix run .#visual-diff -- main` → build/visual-diff/index.html
          visual-diff = obsidianApp {
            name = "visual-diff";
            description = "Screenshot diff of theme.css against a base revision (default: main)";
            command = ''bash scripts/visual-diff.sh "$OBSIDIAN" "$@"'';
          };

          # Screenshots in a headless GNOME Shell with the real compositor:
          # rounded corners (patched Obsidian + snippet), focused and unfocused
          # windows next to GNOME Text Editor → build/gnome-screenshots/
          gnome-screenshots = {
            type = "app";
            meta.description = "Screenshots of the theme in a headless GNOME Shell, next to GNOME Text Editor";
            program = pkgs.lib.getExe (
              pkgs.writeShellApplication {
                name = "gnome-screenshots";
                runtimeInputs = [
                  pkgs.nodejs
                  pkgs.git
                  pkgs.gnome-shell
                  pkgs.dbus
                  pkgs.glib.bin
                  pkgs.gnome-text-editor
                ];
                text = ''
                  cd "$(git rev-parse --show-toplevel)"
                  export NODE_PATH=${self.packages.${system}.lint-tools}/node_modules
                  export FONTCONFIG_FILE=${fonts}
                  # software rendering, no GPU needed
                  export __EGL_VENDOR_LIBRARY_DIRS=${pkgs.mesa}/share/glvnd/egl_vendor.d
                  export LIBGL_DRIVERS_PATH=${pkgs.mesa}/lib/dri GBM_BACKENDS_PATH=${pkgs.mesa}/lib/gbm
                  bash scripts/gnome-session.sh node scripts/screenshots.mjs --desktop \
                    --obsidian ${
                      pkgs.lib.getExe (pkgs.callPackage ./nix/transparent-obsidian.nix { inherit obsidian; })
                    } \
                    --out build/gnome-screenshots "$@"
                '';
              }
            );
          };

          # Regenerate generated/*.scss from the pinned upstream sources:
          # `nix run .#update-generated`
          update-generated = {
            type = "app";
            meta.description = "Regenerate colors and icons from the pinned libadwaita / adwaita-icon-theme";
            program = pkgs.lib.getExe (
              pkgs.writeShellApplication {
                name = "update-generated";
                runtimeInputs = [ pkgs.git ];
                text = ''
                  cd "$(git rev-parse --show-toplevel)"
                  install -m644 ${self.packages.${system}.generated}/*.scss generated/
                  echo "updated generated/ from libadwaita ${pkgs.libadwaita.version}, adwaita-icon-theme ${pkgs.adwaita-icon-theme.version}"
                '';
              }
            );
          };

          # Rebuild theme.css in the working tree: `nix run .#update-css`
          update-css = {
            type = "app";
            meta.description = "Rebuild theme.css from src/ in the working tree";
            program = pkgs.lib.getExe (
              pkgs.writeShellApplication {
                name = "update-css";
                runtimeInputs = [
                  pkgs.dart-sass
                  pkgs.git
                ];
                text = ''
                  cd "$(git rev-parse --show-toplevel)"
                  bash scripts/build-css.sh
                  echo "updated theme.css and snippets/"
                '';
              }
            );
          };
        }
      );

      checks = forAllSystems (
        system: pkgs: {
          # generated/ must match what the pinned upstream sources produce.
          generated-up-to-date = pkgs.runCommand "generated-up-to-date" { } ''
            for f in _adwaita_colors.scss _adwaita_metrics.scss _adw_icons.scss; do
              if ! diff -u ${./generated}/$f ${self.packages.${system}.generated}/$f; then
                echo >&2
                echo "generated/$f is out of date with the pinned upstream sources." >&2
                echo "Run 'just generate' or 'nix run .#update-generated' and commit the result." >&2
                exit 1
              fi
            done
            touch $out
          '';

          # The committed theme.css must be exactly what the SCSS compiles to.
          # Obsidian loads theme.css straight from the repository.
          theme-css-up-to-date = pkgs.runCommand "theme-css-up-to-date" { } ''
            if ! diff -u ${./theme.css} ${self.packages.${system}.theme}/theme.css \
              || ! diff -u ${./snippets/adwaita-rounded-corners.css} \
                ${self.packages.${system}.theme.snippet}/adwaita-rounded-corners.css; then
              echo >&2
              echo "theme.css or snippets/ are out of date with src/." >&2
              echo "Run 'just css' or 'nix run .#update-css' and commit the result." >&2
              exit 1
            fi
            touch $out
          '';

          # Same commands as `just lint`.
          lint =
            pkgs.runCommand "lint"
              {
                nativeBuildInputs = [
                  self.packages.${system}.lint-tools
                  pkgs.shellcheck
                  pkgs.nixfmt
                  pkgs.just
                ];
              }
              ''
                cp -r ${self} src && chmod -R u+w src && cd src
                # stylelint resolves its config packages from ./node_modules
                ln -s ${self.packages.${system}.lint-tools}/node_modules node_modules
                export HOME=$TMPDIR
                stylelint 'src/**/*.scss'
                prettier --check .
                shellcheck scripts/*.sh
                nixfmt --check flake.nix nix/*.nix
                just --fmt --check --unstable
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

      # Home Manager module, extends programs.obsidian (see nix/home-manager.nix)
      homeModules.default = import ./nix/home-manager.nix self;

      devShells = forAllSystems (
        system: pkgs: {
          default = pkgs.mkShell {
            packages = with pkgs; [
              just
              watchexec
              dart-sass
              jq
              shellcheck
              nixfmt
              self.packages.${system}.lint-tools
            ];
          };
        }
      );
    };
}
