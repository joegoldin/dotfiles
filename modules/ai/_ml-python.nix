pkgs:
pkgs.python3.withPackages (ps: [
  ps.datasets
  ps.scikit-learn
  ps.torch
  ps.torchvision
  ps.transformers
  # Keep the existing leaf override: the async printer tests are flaky in the sandbox.
  (ps.wandb.overrideAttrs (old: {
    disabledTestPaths = (old.disabledTestPaths or [ ]) ++ [
      "tests/unit_tests/test_lib/test_printer_asyncio.py"
    ];
  }))
])
