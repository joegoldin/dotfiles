_: {
  den.aspects.gh.homeManager =
    {
      pkgs,
      ...
    }:
    {
      programs.gh = {
        enable = true;
        extensions = [
          pkgs.gh-dash
          pkgs.gh-pr-review
          pkgs.gh-stack
        ];
      };
    };
}
