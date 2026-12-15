{
  description = "Obsidian theme in the style of GNOME Adwaita";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  # only for the NixOS VM test (nix/nixos-test.nix)
  inputs.home-manager = {
    url = "github:nix-community/home-manager";
    inputs.nixpkgs.follows = "nixpkgs";
  };
  # only for `make demo`: the desktop's accent color and window buttons
  inputs.obsidian-gnome-integration = {
    url = "github:birneee/obsidian-gnome-integration";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs =
    {
      self,
      nixpkgs,
      home-manager,
      obsidian-gnome-integration,
    }:
    let
      # a GNOME theme: Linux only
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f system nixpkgs.legacyPackages.${system});

      manifest = builtins.fromJSON (builtins.readFile ./manifest.json);

      # generated/ and the scripts that write it (make generate)
      generatedFiles = [
        "_adwaita_colors.scss"
        "_adwaita_metrics.scss"
        "_adwaita_icons.scss"
      ];
      generators = [
        ./scripts/gen-adwaita-colors.py
        ./scripts/gen-adwaita-metrics.py
        ./scripts/gen-adwaita-icons.sh
      ];

      # Obsidian is unfree, so it is the only package allowed to be.
      obsidianFor =
        system:
        (import nixpkgs {
          inherit system;
          config.allowUnfreePredicate = p: nixpkgs.lib.getName p == "obsidian";
        }).obsidian;

      # All tools for the Makefile: `nix develop`, `nix run .#demo`.
      lintTools =
        system: pkgs: with pkgs; [
          gnumake
          shellcheck
          nixfmt
          self.packages.${system}.node-tools
        ];
      tools =
        system: pkgs:
        with pkgs;
        lintTools system pkgs
        ++ [
          dart-sass
          python3
          nodejs
          jq
          git
          xvfb-run
          ffmpeg-headless
          curl
          watchexec
          # headless GNOME Shell for gnome-screenshots and demo-nested
          gnome-shell
          dbus
          glib.bin
          pipewire
          wireplumber
          gnome-text-editor
        ];

      # Environment for the Makefile, by purpose:
      # the pinned upstream sources (make generate)
      # (unpacked release tarballs; srcOnly would also pull their build inputs)
      upstreamEnv =
        pkgs:
        let
          unpacked =
            pkg:
            pkgs.runCommand "${pkg.pname}-${pkg.version}-source" { } ''
              mkdir $out
              tar -xf ${pkg.src} -C $out --strip-components=1
            '';
        in
        {
          LIBADWAITA_SRC = "${unpacked pkgs.libadwaita}";
          ICON_THEME_SRC = "${unpacked pkgs.adwaita-icon-theme}";
        };
      # Obsidian, fonts and GNOME Shell (screenshots, demo)
      obsidianEnv = system: pkgs: {
        NODE_PATH = "${self.packages.${system}.node-tools}/node_modules";
        # only these fonts and fontconfig's default rules, nothing of the host:
        # the same rendering everywhere; GNOME's fonts for the generic families
        FONTCONFIG_FILE = pkgs.writeText "fonts.conf" ''
          <?xml version="1.0"?>
          <!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
          <fontconfig>
            <include>${pkgs.fontconfig.out}/etc/fonts/conf.d</include>
            <dir>${pkgs.adwaita-fonts}</dir>
            <dir>${pkgs.noto-fonts-color-emoji}</dir>
            <cachedir prefix="xdg">fontconfig</cachedir>
            <alias binding="same"><family>sans-serif</family><prefer><family>Adwaita Sans</family></prefer></alias>
            <alias binding="same"><family>system-ui</family><prefer><family>Adwaita Sans</family></prefer></alias>
            <alias binding="same"><family>monospace</family><prefer><family>Adwaita Mono</family></prefer></alias>
          </fontconfig>
        '';
        OBSIDIAN = pkgs.lib.getExe (obsidianFor system);
        OBSIDIAN_TRANSPARENT = pkgs.lib.getExe (
          pkgs.callPackage ./nix/transparent-obsidian.nix { obsidian = obsidianFor system; }
        );
        # GNOME's default wallpaper for the store thumbnail and the README
        # banner, as JPEG (Chromium can't read JPEG XL)
        WALLPAPER = "${pkgs.runCommand "gnome-wallpaper.jpg" { nativeBuildInputs = [ pkgs.imagemagick ]; }
          ''
            magick ${pkgs.gnome-backgrounds}/share/backgrounds/gnome/adwaita-l.jxl \
              -resize 1920x1080^ -quality 90 $out
          ''
        }";
        # software rendering for GNOME Shell, no GPU needed
        __EGL_VENDOR_LIBRARY_DIRS = "${pkgs.mesa}/share/glvnd/egl_vendor.d";
        LIBGL_DRIVERS_PATH = "${pkgs.mesa}/lib/dri";
        GBM_BACKENDS_PATH = "${pkgs.mesa}/lib/gbm";
      };
      # the demo with plugins: the desktop's accent color, the theme's options
      demoEnv =
        system: pkgs:
        obsidianEnv system pkgs
        // {
          DEMO_PLUGINS = toString [
            obsidian-gnome-integration.packages.${system}.default
            self.packages.${system}.style-settings
          ];
        };
    in
    {
      packages = forAllSystems (
        system: pkgs: {
          # theme.css + manifest.json (what Obsidian installs), and the rounded
          # corners snippet: `make`
          theme = pkgs.stdenvNoCC.mkDerivation {
            pname = "obsidian-adwaita-theme";
            inherit (manifest) version;
            src = pkgs.lib.fileset.toSource {
              root = ./.;
              fileset = pkgs.lib.fileset.unions (
                [
                  ./Makefile
                  ./src
                  ./manifest.json
                ]
                ++ map (f: ./generated + "/${f}") generatedFiles
              );
            };
            outputs = [
              "out"
              "snippet"
            ];
            nativeBuildInputs = [
              pkgs.gnumake
              pkgs.dart-sass
            ];
            buildFlags = [
              "theme.css"
              "snippets/adwaita-rounded-corners.css"
            ];
            installPhase = ''
              install -Dm644 -t $out theme.css manifest.json
              install -Dm644 -t $snippet snippets/adwaita-rounded-corners.css
            '';
          };
          default = self.packages.${system}.theme;

          # the Style Settings plugin, for the theme's options (not in nixpkgs)
          style-settings = pkgs.callPackage ./nix/style-settings.nix { };

          # generated/*.scss from the libadwaita and adwaita-icon-theme sources
          # pinned in nixpkgs (flake.lock): `make generate`
          generated = pkgs.stdenvNoCC.mkDerivation {
            name = "obsidian-adwaita-theme-generated";
            src = pkgs.lib.fileset.toSource {
              root = ./.;
              fileset = pkgs.lib.fileset.unions (
                [
                  ./Makefile
                  ./src/adwaita-icons.txt
                ]
                ++ generators
              );
            };
            nativeBuildInputs = [
              pkgs.gnumake
              pkgs.python3
            ];
            env = upstreamEnv pkgs;
            buildFlags = [ "generate" ];
            preBuild = "mkdir generated";
            installPhase = "install -Dm644 -t $out generated/*.scss";
          };

          # screenshots, comparisons, clips and the store preview: `make screenshots`
          screenshots = pkgs.stdenvNoCC.mkDerivation {
            name = "obsidian-adwaita-theme-screenshots";
            # only what the screenshots depend on, not README, docs or CI
            src = pkgs.lib.fileset.toSource {
              root = ./.;
              fileset = pkgs.lib.fileset.unions (
                [
                  ./Makefile
                  ./manifest.json
                  ./theme.css
                  ./snippets
                  ./src
                  ./scripts/screenshots.mjs
                  ./scripts/gnome-session.sh
                  ./tests
                ]
                ++ map (f: ./generated + "/${f}") generatedFiles
              );
            };
            nativeBuildInputs = tools system pkgs;
            env = obsidianEnv system pkgs;
            buildFlags = [ "screenshots" ];
            preBuild = "export HOME=$TMPDIR";
            installPhase = ''
              mkdir $out
              cp -r generated/screenshots generated/videos generated/theme-store-preview.png $out/
            '';
          };

          # window screenshots in a headless GNOME Shell: `make gnome-screenshots`
          gnome-screenshots = self.packages.${system}.screenshots.overrideAttrs {
            name = "obsidian-adwaita-theme-gnome-screenshots";
            buildFlags = [ "gnome-screenshots" ];
            installPhase = "cp -r build/gnome-screenshots $out";
          };

          # NixOS VM test with GNOME, by hand only (needs KVM): `make nixos-test`
          nixos-test = import ./nix/nixos-test.nix { inherit pkgs self home-manager; };

          # Node tools (prettier, stylelint, playwright-core, pixelmatch) at the
          # versions pinned in package-lock.json.
          node-tools = pkgs.buildNpmPackage {
            pname = "obsidian-adwaita-theme-node-tools";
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
              mkdir -p $out/bin
              cp -r node_modules $out/node_modules
              makeWrapper ${pkgs.lib.getExe pkgs.nodejs} $out/bin/prettier \
                --add-flags $out/node_modules/prettier/bin/prettier.cjs
              makeWrapper ${pkgs.lib.getExe pkgs.nodejs} $out/bin/stylelint \
                --add-flags $out/node_modules/stylelint/bin/stylelint.mjs
            '';
          };
        }
      );

      # `nix fmt`
      formatter = forAllSystems (system: pkgs: pkgs.nixfmt-tree);

      # `nix run .#demo` (= make demo): Obsidian with the theme and the
      # Showcase note. Works without a checkout, too.
      apps = forAllSystems (
        system: pkgs: {
          demo = {
            type = "app";
            meta.description = "Try the theme: Obsidian with the theme, rounded corners, the desktop's accent color and the options";
            program = pkgs.lib.getExe (
              pkgs.writeShellApplication {
                name = "demo";
                runtimeInputs = tools system pkgs;
                text = ''
                  ${pkgs.lib.concatStrings (
                    pkgs.lib.mapAttrsToList (k: v: "export ${k}=${pkgs.lib.escapeShellArg v}\n") (demoEnv system pkgs)
                  )}
                  dir=$(git rev-parse --show-toplevel 2>/dev/null || true)
                  [ -f "$dir/scripts/screenshots.mjs" ] || dir=${self}
                  make -C "$dir" "''${@:-demo}"
                '';
              }
            );
          };
        }
      );

      checks = forAllSystems (
        system: pkgs:
        let
          inherit (self.packages.${system}) theme generated;
          # committed files must be exactly what their sources produce
          upToDate =
            name: fix: files:
            pkgs.runCommand name { } ''
              ${pkgs.lib.concatMapStrings (f: ''
                diff -u ${./. + "/${f.file}"} ${f.built} \
                  || { echo "${f.file} is out of date, run '${fix}' and commit the result." >&2; exit 1; }
              '') files}
              touch $out
            '';
        in
        {
          # generated/ from the pinned upstream sources
          generated-up-to-date = upToDate "generated-up-to-date" "make generate" (
            map (f: {
              file = "generated/${f}";
              built = "${generated}/${f}";
            }) generatedFiles
          );

          # Obsidian loads theme.css straight from the repository
          theme-css-up-to-date = upToDate "theme-css-up-to-date" "make" [
            {
              file = "theme.css";
              built = "${theme}/theme.css";
            }
            {
              file = "snippets/adwaita-rounded-corners.css";
              built = "${theme.snippet}/adwaita-rounded-corners.css";
            }
          ];

          # docs/options.md from the Style Settings in src/theme.scss
          docs-up-to-date = upToDate "docs-up-to-date" "make" [
            {
              file = "docs/options.md";
              built = pkgs.runCommand "options.md" { nativeBuildInputs = [ pkgs.python3 ]; } ''
                python3 ${./scripts/gen-options-doc.py} ${./src/theme.scss} > $out
              '';
            }
          ];

          # make lint
          lint = pkgs.runCommand "lint" { nativeBuildInputs = lintTools system pkgs; } ''
            cp -r ${self} src && chmod -R u+w src && cd src
            # stylelint resolves its config packages from ./node_modules
            ln -s ${self.packages.${system}.node-tools}/node_modules node_modules
            export HOME=$TMPDIR
            make lint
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

      # `nix develop`: everything the Makefile needs
      devShells = forAllSystems (
        system: pkgs: {
          default = pkgs.mkShell {
            packages = tools system pkgs;
            env = upstreamEnv pkgs // demoEnv system pkgs;
            # stylelint resolves its config packages from ./node_modules
            shellHook = "ln -sfn $NODE_PATH node_modules";
          };
        }
      );
    };
}
