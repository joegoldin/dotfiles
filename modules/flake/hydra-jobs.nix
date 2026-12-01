{
  config,
  inputs,
  lib,
  ...
}:
let
  domains = import "${inputs.dotfiles-secrets}/domains.nix";
  jobFor =
    host:
    let
      job = host.config.system.build.toplevel;
    in
    # Hydra's My Jobs dashboard uses build metadata, not the project owner.
    job
    // {
      meta = (job.meta or { }) // {
        maintainers = (job.meta.maintainers or [ ]) ++ [ { email = domains.hydraMaintainerEmail; } ];
      };
    };
in
{
  # Preserve the Garnix build set: Linux systems only, excluding scarab.
  flake.hydraJobs = lib.mapAttrs (_: jobFor) (
    removeAttrs config.flake.nixosConfigurations [ "scarab" ]
  );
}
