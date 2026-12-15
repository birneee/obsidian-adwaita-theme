# Obsidian with a transparent window, for rounded corners. The vault window
# already defaults to a transparent background color, but isn't created as a
# transparent window and later sets the theme's color as background: two
# edits in main.js. The build fails if Obsidian changed that code.
# Used by the Home Manager module and `nix develop` (make gnome-screenshots, demo).
{ obsidian }:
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
})
