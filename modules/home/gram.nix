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
      gram = import ./_gram/package.nix {
        pkgs = pkgs.unstable;
        src = inputs.gram;
      };
      isLinux = pkgs.stdenv.hostPlatform.isLinux;
      dotnet = pkgs.unstable.dotnet-sdk_10;
      extensions = import ./_gram/extensions.nix {
        inherit lib;
        packaged = inputs.gram-extensions.packages.${pkgs.stdenv.hostPlatform.system};
      };
      extensionDir =
        if isLinux then
          "${config.xdg.dataHome}/gram/extensions"
        else
          "${config.home.homeDirectory}/Library/Application Support/Gram/extensions";
      settings =
        import ./_gram/settings.nix
        // lib.optionalAttrs isLinux {
          lsp.roslyn.binary.env.DOTNET_ROOT = "${dotnet}/share/dotnet";
        };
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
      home = {
        packages = [ gram ] ++ lib.optional isLinux dotnet;
        sessionVariables = {
          EDITOR = "gram --wait";
          VISUAL = "gram --wait";
        }
        // lib.optionalAttrs isLinux { DOTNET_ROOT = "${dotnet}/share/dotnet"; };
        file = extensionFiles;
      };
      xdg.configFile = {
        "gram/settings.jsonc".text = builtins.toJSON settings;
        "gram/keymap.jsonc".text = builtins.toJSON (import ./_gram/keymap.nix);
      };
    };
}
