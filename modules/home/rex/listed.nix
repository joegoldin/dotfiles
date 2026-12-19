{ den, ... }:
{
  den.aspects.rex-listed = {
    includes = [ den.aspects.rex ];
    homeManager =
      { lib, ... }:
      {
        options.dotfiles.rex.listed = lib.mkOption {
          type = lib.types.bool;
          default = true;
          readOnly = true;
          internal = true;
          description = "Whether the host appears in and receives the generated Rex host list.";
        };
      };
  };
}
