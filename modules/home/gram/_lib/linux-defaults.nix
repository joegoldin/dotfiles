{ lib, pkgs }:
let
  editor = "app.liten.Gram.desktop";
  sourceTypes = {
    "application/x-jsonc" = "jsonc";
    "text/x-nix" = "nix";
    "text/x-swift" = "swift";
  };
  associations = lib.genAttrs (
    [
      "application/geo+json"
      "application/javascript"
      "application/json"
      "application/schema+json"
      "application/sql"
      "application/toml"
      "application/x-fishscript"
      "application/x-perl"
      "application/x-php"
      "application/x-ruby"
      "application/x-shellscript"
      "application/x-yaml"
      "application/xml"
      "application/yaml"
      "text/css"
      "text/javascript"
      "text/markdown"
      "text/plain"
      "text/rust"
      "text/x-c++hdr"
      "text/x-c++src"
      "text/x-chdr"
      "text/x-csharp"
      "text/x-csrc"
      "text/x-elixir"
      "text/x-go"
      "text/x-java"
      "text/x-kotlin"
      "text/x-lua"
      "text/x-makefile"
      "text/x-patch"
      "text/x-python"
      "text/x-python3"
      "text/x-ruby"
      "text/x-script.python"
      "text/x-scss"
      "text/x-shellscript"
      "text/x-sql"
      "text/xml"
    ]
    ++ builtins.attrNames sourceTypes
  ) (_: editor);
in
{
  # These extensions have no glob in the system shared-mime-info database.
  mimePackage = pkgs.writeTextDir "share/mime/packages/gram-source-types.xml" ''
    <?xml version="1.0" encoding="UTF-8"?>
    <mime-info xmlns="http://www.freedesktop.org/standards/shared-mime-info">
    ${lib.concatStringsSep "\n" (
      lib.mapAttrsToList (mime: ext: ''
        <mime-type type="${mime}">
          <sub-class-of type="text/plain"/>
          <glob pattern="*.${ext}"/>
        </mime-type>
      '') sourceTypes
    )}
    </mime-info>
  '';

  mimeApps = {
    enable = true;
    defaultApplications = associations;
    # Some of these types are not advertised by Gram's upstream desktop entry.
    associations.added = associations;
  };
}
