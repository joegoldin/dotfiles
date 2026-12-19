# Decky keys settings and runtime data by plugin directory, not display name.
{
  den.aspects.malenia.nixos =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      decky = config.jovian.decky-loader;
      # The store API lists SHA-256 digests at https://plugins.deckbrew.xyz/plugins.
      storePlugin =
        version: sha256:
        pkgs.fetchurl {
          name = "decky-plugin-${version}.zip";
          url = "https://cdn.tzatzikiweeb.moe/file/steam-deck-homebrew/versions/${sha256}.zip";
          inherit sha256;
        };
      plugins = {
        Bluetooth = storePlugin "3.1.1" "f07f7b74f31da15b5e3a8234a3f00faa01365b56b8f496aca7bb79120be7b8a5";
        hltb-for-deck = storePlugin "2.0.12" "bd54a23b0b8ec0798aa590e5be236522a593529d7680e77fb888e2971bf3d558";
        SDH-AudioLoader = storePlugin "1.6.1" "fd5a090c2e2cd4da6723d7bd08937ab31b9f8d4663510431713da531343e303f";
        decky-steamgriddb = storePlugin "1.8.1" "e84f5b1f111af8862b06218479491fbf61036e1bfd9f16f93f9901e9b9ebc5e0";
        MagicPodsDecky = storePlugin "2.0.25" "d06db1056c38c1217b502815edf4356681d8312c071f601cc2edb7b6e80998dd";
        protondb-decky = storePlugin "1.3.4" "90a3453ac02709cad64096e7539fd8141fa56f99ae3441fc24a4990dc9684358";
        SDH-AnimationChanger = storePlugin "1.3.2" "f2c62b90ca60d8a80b6d0f75d8027552b1509c7a05842c6f4a24a9072846d133";
        SDH-CssLoader = storePlugin "2.1.3" "99beaf1374af82408e6d056e0b0147e5fca544e1035fa7ab88419231697bc231";
        SDH-GameThemeMusic = storePlugin "1.7.1-1" "9ce293ab4db212c03c6b96dfbc5e4d92e874d33387463f53223773921f75a80e";
        TabMaster = storePlugin "3.1.1" "cbbea485a2cf74f96980146fdb5d1266de9fe773316bdb0328be043120748dfd";
        dock-display = pkgs.fetchurl {
          url = "https://github.com/Kernien/dock-display/releases/download/v1.0.0/dock-display.zip";
          hash = "sha256-+Qrj5ZhI+14qH3c5hA9jFEP1uWDyPIKTP5taN+SC2sw=";
        };
      };
      bundle = pkgs.stdenvNoCC.mkDerivation {
        name = "malenia-decky-plugins";
        dontUnpack = true;
        nativeBuildInputs = [
          pkgs.unzip
          pkgs.autoPatchelfHook
        ];
        # MagicPods ships a native Bluetooth helper.
        buildInputs = with pkgs; [
          bluez
          openssl
          libpulseaudio
          systemdLibs
          zlib
          stdenv.cc.cc.lib
        ];
        installPhase = ''
          mkdir -p "$out"
          cd "$out"
          ${lib.concatStringsSep "\n" (
            lib.mapAttrsToList (name: src: ''
              unzip -q ${src} '${name}/*'
              test -s ${name}/plugin.json
              test -s ${name}/dist/index.js
            '') plugins
          )}
          chmod +x MagicPodsDecky/bin/magicpodscore

          # Keep aiohttp's certificate checks for sound pack downloads.
          substituteInPlace SDH-AudioLoader/audio_remoteinstall.py \
            --replace-fail ', connector=aiohttp.TCPConnector(verify_ssl=False)' ""

          # Dock Display replaces the service PATH with SteamOS paths.
          substituteInPlace dock-display/main.py \
            --replace-fail '"/usr/bin:/bin"' '"${
              lib.makeBinPath [
                pkgs.util-linux
                pkgs.jovianPackages.gamescope
              ]
            }"'

          # The Decky installer normally downloads yt-dlp separately. The store
          # is read-only, so don't chmod the executable on each search.
          mkdir -p SDH-GameThemeMusic/bin
          ln -s ${lib.getExe pkgs.yt-dlp} SDH-GameThemeMusic/bin/yt-dlp
          substituteInPlace SDH-GameThemeMusic/main.py \
            --replace-fail 'path.chmod(0o755) if path.exists() else None' 'path.stat()'
        '';
      };
    in
    lib.mkIf decky.enable {
      system.build.deckyPlugins = bundle;
      # Run after Jovian prepares the state directory, before Decky scans plugins.
      systemd.services.decky-loader.preStart = lib.mkAfter ''
        cd ${lib.escapeShellArg decky.stateDir}
        # Never follow a redirected directory when moving existing installs as root.
        test ! -L plugins && test ! -L plugins-before-nix || exit 1
        mkdir -p plugins
        for name in ${lib.escapeShellArgs (builtins.attrNames plugins)}; do
          dest="plugins/$name"
          if [ -e "$dest" ] && [ ! -L "$dest" ]; then
            mkdir -p plugins-before-nix
            mv -T --backup=numbered "$dest" "plugins-before-nix/$name"
          fi
          ln -sfnT "${bundle}/$name" "$dest"
        done
        # Retire only links created by this module when a pin is removed.
        for link in plugins/*; do
          [ -L "$link" ] || continue
          case "$(readlink "$link")" in
            /nix/store/*-malenia-decky-plugins/"''${link##*/}")
              if [ ! -d "${bundle}/''${link##*/}" ]; then
                unlink "$link"
              fi
              ;;
          esac
        done
      '';
    };
}
