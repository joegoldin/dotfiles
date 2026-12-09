{
  description = "Crane with fixed Git source hashes for the pinned Punktfunk workspace";

  inputs.upstream.url = "github:ipetkov/crane/47b6b27ed9a3a9181415e4367d0c30ab2a0e0250";

  outputs =
    { upstream, ... }:
    upstream.outputs
    // {
      mkLib =
        pkgs:
        (upstream.mkLib pkgs).overrideScope (
          _: prev: {
            # Remove this adapter when Punktfunk's own outputHashes contains these sources.
            # Prefetch with submodules=1 and lfs=1, matching Crane's fetchgit.
            vendorCargoDeps =
              args:
              prev.vendorCargoDeps (
                args
                // {
                  outputHashes =
                    (builtins.fromJSON (builtins.readFile ./git-hashes.json)) // (args.outputHashes or { });
                }
              );
          }
        );
    };
}
