# The Style Settings plugin (not in nixpkgs), from its GitHub release: the
# theme's options in Obsidian's settings. Used by `make demo`, and in Home
# Manager with programs.obsidian.defaultSettings.communityPlugins.
{ stdenvNoCC, fetchurl }:
let
  version = "1.0.9";
  release = file: hash: {
    inherit file;
    src = fetchurl {
      url = "https://github.com/mgmeyers/obsidian-style-settings/releases/download/${version}/${file}";
      inherit hash;
    };
  };
  files = [
    (release "main.js" "sha256-GCirqs2rTFV4twWmJcWFswUS+O+tTHz8WhjnDMNVdGg=")
    (release "manifest.json" "sha256-nP/cIM8qoTVIIOAFC2lLD5tXZEbj1dRKNq6LAYflv7g=")
    (release "styles.css" "sha256-7nk30r5QZTqJzLMK5fBXKyNQfVt/EyjQBScaNjB1v9g=")
  ];
in
stdenvNoCC.mkDerivation {
  pname = "obsidian-style-settings";
  inherit version;
  dontUnpack = true;
  installPhase = ''
    mkdir $out
    ${toString (map (f: "cp ${f.src} $out/${f.file};") files)}
  '';
}
