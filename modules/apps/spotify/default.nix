{
  config,
  lib,
  inputs,
  ...
}:
let
  cfg = config.apps.spotify;
in
{
  options.apps.spotify.enable = lib.mkEnableOption "Spotify with spicetify (wallpaper-themed + extensions)";

  config = lib.mkIf cfg.enable {
    home.extraOptions =
      {
        osConfig,
        pkgs,
        lib,
        ...
      }:
      let
        spicePkgs = inputs.spicetify-nix.legacyPackages.${pkgs.stdenv.hostPlatform.system};
      in
      {
        imports = [ inputs.spicetify-nix.homeManagerModules.default ];

        programs.spicetify = {
          enable = true;

          enabledExtensions = with spicePkgs.extensions; [
            shuffle
            groupSession # listen-along links
            powerBar # spotlight-style search
            songStats
            history
            skipOrPlayLikedSongs
            goToSong
            playlistIntersection
            playNext
            fullScreen # shows lyricsPlus lyrics when both are on
          ];

          # name = the CustomApps folder each upstream installer uses
          enabledCustomApps =
            (with spicePkgs.apps; [
              marketplace
              localFiles
              lyricsPlus # scrolling lyrics
            ])
            ++ [
              {
                name = "playlist-maker";
                # prebuilt dist branch, no tags. It and marketplace bundle
                # different Dexie versions under one global key, and whichever
                # loads second throws; give playlist-maker its own key. Drop
                # once both ship the same Dexie version.
                src =
                  let
                    dist = pkgs.fetchFromGitHub {
                      owner = "Pithaya";
                      repo = "spicetify-apps-dist";
                      rev = "9fd89fb40a53e4cfbf0953d34f806f4a8a36fc64";
                      hash = "sha256-Td77fBBDcZQPn6KKS3xk3FcRfG42uE0RjCnRzSRcACI=";
                    };
                  in
                  pkgs.runCommand "playlist-maker" { } ''
                    cp -r ${dist} $out
                    chmod -R u+w $out
                    substituteInPlace $out/index.js $out/extension.js --replace-fail \
                      'Symbol.for("Dexie")' 'Symbol.for("Dexie-playlist-maker")'
                  '';
              }
              {
                name = "constellation";
                # repo only has TypeScript sources; the release zip is the build
                src = pkgs.fetchzip {
                  url = "https://github.com/Prog-Jacob/spicetify-apps/releases/download/constellation-v1.3.0/spicetify-constellation.release.zip";
                  hash = "sha256-aikXl6z/T2rOPg2oGUhjaAdjplXv/65SSn87ox9DC6Q=";
                };
              }
              {
                name = "wave";
                # manifest.json ships with a UTF-8 BOM, which makes spicetify
                # silently skip its extension.js; drop once upstream removes it
                src = pkgs.fetchFromGitHub {
                  owner = "WhyTunesWorkspace";
                  repo = "spotwave";
                  tag = "v0.8.0";
                  hash = "sha256-6eCd39fhFcJN0JZIEY4xB+rNNfv3kbCfLpWOgLnlY+E=";
                  rootDir = "app";
                  postFetch = "sed -i '1s/^\\xEF\\xBB\\xBF//' $out/manifest.json";
                };
              }
              {
                name = "blind-test";
                src = pkgs.fetchFromGitHub {
                  owner = "embark454";
                  repo = "spicetify-blind-test";
                  tag = "v0.3.4";
                  hash = "sha256-gpjAvzcKPKfPlL8+02MgEfda25Ri8pGOpCEcaC2V/Dk=";
                };
              }
            ];

          theme = spicePkgs.themes.sleek;

          # spicetify bakes colours into the store build at apply time, which
          # no runtime change can reach, but reads Apps/xpui/colors.css
          # separately — symlink that to matugen's rendered file instead.
          # Drop if spicetify-nix ever grows a runtime colour file of its own.
          spotifyPackage = pkgs.spotify.overrideAttrs (old: {
            # hardcoded, not osConfig.users.users.otis.home: this splices into
            # the store derivation's postFixup, so the path can't depend on
            # the evaluating user
            postFixup = (old.postFixup or "") + ''
              ln -sf /home/otis/.config/spicetify-dms/colors.css $out/share/spotify/Apps/xpui/colors.css
            '';
          });
        };

        # niri bits live here, not niri/bindings.nix + niri/rules.nix, so the
        # whole feature stays in one file
        programs.niri.settings = lib.mkIf osConfig.desktop.niri.enable {
          binds."Mod+Alt+F".action.spawn = [ "spotify" ]; # F because S/P/T are taken

          window-rules = lib.mkAfter [
            {
              matches = [
                # app-id case has changed between spotify releases
                { app-id = "^spotify$"; }
                { app-id = "^Spotify$"; }
              ];
              open-floating = true;
              default-column-width.proportion = 0.75; # bigger than cliamp's float
              default-window-height.proportion = 0.8;
            }
          ];
        };
      };

    theming.matugen.templates.spotify = {
      input = ./colors.css;
      output = "${config.users.users.otis.home}/.config/spicetify-dms/colors.css";
    };
  };
}
