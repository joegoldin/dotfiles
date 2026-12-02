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
                  outputHashes = {
                    "git+https://github.com/unom-io/hermir?rev=ec32fd908c816178f2e80c07c6ff313cd42d237c#ec32fd908c816178f2e80c07c6ff313cd42d237c" =
                      "sha256-SAmvrccm8i8V1lZxxg0U4ys5ggHMTnz5lrOngZZtO5A=";
                    "git+https://github.com/unom-io/omur?rev=18981af0cd66380b06cbf520ce340f51a195cc8c#18981af0cd66380b06cbf520ce340f51a195cc8c" =
                      "sha256-RKpiC4Wod7drx9m+8Fsju8yUdcMqSpcjs4Yg6whN9kM=";
                    "git+https://github.com/unom-io/usbfs-iso?rev=cb838399ad63c4c34bf47d8f1a920d9042274831#cb838399ad63c4c34bf47d8f1a920d9042274831" =
                      "sha256-vsoJtTe8fL6FaLSAgHrOlMjm8yCOeRtApAUk7axZTSQ=";
                  }
                  // (args.outputHashes or { });
                }
              );
          }
        );
    };
}
