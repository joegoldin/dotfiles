{ inputs, ... }:
{
  den.aspects.gram.homeManager =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    let
      gram = import ./_lib/package.nix {
        pkgs = pkgs.unstable;
        src = inputs.gram;
        rustOverlay = inputs.gram-rust-overlay;
      };
      isLinux = pkgs.stdenv.hostPlatform.isLinux;
      darwinApps = config.targets.darwin;
      darwinAppDirectory =
        if darwinApps.copyApps.enable then
          darwinApps.copyApps.directory
        else if darwinApps.linkApps.enable then
          darwinApps.linkApps.directory
        else
          null;
      linuxDefaults = import ./_lib/linux-defaults.nix { inherit lib pkgs; };
      dotnet = pkgs.unstable.dotnet-sdk_10;
      extensions = import ./_lib/extensions.nix {
        inherit lib;
        packaged = inputs.gram-extensions.packages.${pkgs.stdenv.hostPlatform.system};
      };
      extensionDir =
        if isLinux then
          "${config.xdg.dataHome}/gram/extensions"
        else
          "${config.home.homeDirectory}/Library/Application Support/Gram/extensions";
      settings = import ./_lib/settings.nix { inherit (config.home) profileDirectory; } // {
        # Nixpkgs dropped the archived erlang-ls. Gram also supports its successor.
        languages.Erlang.language_servers = [
          "elp"
          "!erlang-ls"
          "..."
        ];
        lsp =
          import ./_lib/language-servers.nix { inherit pkgs; }
          // lib.optionalAttrs isLinux { roslyn.binary.env.DOTNET_ROOT = "${dotnet}/share/dotnet"; };
      };
      sync =
        name: value:
        let
          args = [
            "${pkgs.nodejs}/bin/node"
            ./_lib/sync-jsonc.cjs
            (pkgs.callPackage ./_lib/jsonc-parser.nix { })
            (pkgs.writeText "gram-${name}.json" (builtins.toJSON value))
            "${config.xdg.configHome}/gram/${name}.jsonc"
            "${config.xdg.stateHome}/gram/dotfiles/${name}.json"
          ];
        in
        "run ${lib.escapeShellArgs (map toString args)}";
      # Link individual extensions; Gram's own installs must remain writable.
      extensionFiles = lib.mapAttrs' (
        id: package:
        lib.nameValuePair "${extensionDir}/installed/${id}" {
          source = package;
          onChange = "run rm -f ${lib.escapeShellArg "${extensionDir}/index.json"}";
        }
      ) extensions;
    in
    {
      xdg.mimeApps = lib.mkIf isLinux linuxDefaults.mimeApps;
      home = {
        packages = [
          gram
        ]
        ++ lib.optionals isLinux [
          dotnet
          linuxDefaults.mimePackage
        ];
        sessionVariables = {
          EDITOR = "gram --wait";
          VISUAL = "gram --wait";
        }
        // lib.optionalAttrs isLinux { DOTNET_ROOT = "${dotnet}/share/dotnet"; };
        file = extensionFiles;
        activation = {
          gramConfig = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
            ${sync "settings" settings}
            ${sync "keymap" (import ./_lib/keymap.nix)}
          '';
          gramDefaultEditor = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin (
            lib.hm.dag.entryAfter
              [
                "linkGeneration"
                "copyApps"
                "trampolineApps"
              ]
              ''
                ${lib.optionalString (darwinAppDirectory != null) ''
                  # Register the real bundle before asking Launch Services to make it the handler.
                  run /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f \
                    "$HOME"/${lib.escapeShellArg "${darwinAppDirectory}/Gram.app"}
                ''}
                run /usr/bin/osascript -l JavaScript ${./_lib/default-editor.js}
              ''
          );
        };
      };
    };
}
