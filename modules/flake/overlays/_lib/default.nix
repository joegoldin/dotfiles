# This file defines overlays
{ inputs, packageSets, ... }:
let
  # Dependency fixes applied inside the shared unstable package set.
  unstableOverlays = [
    inputs.tinygrad-nix.overlays.default
    (uFinal: uPrev: {
      pulsemeeter = uPrev.pulsemeeter.overrideAttrs (oldAttrs: {
        src = uPrev.fetchFromGitHub {
          owner = "joegoldin";
          repo = "pulsemeeter";
          rev = "b87dd7f220e18f21795e1b718290c986b19c4907";
          hash = "sha256-B3wbAxL+6Tw83BwwvbGz4I+ZhaZSFpus/qlbxi9w8mw=";
        };
        patches = [ ];
      });

      # ibis-framework: duckdb import fails during pythonImportsCheck in nixpkgs
      python313Packages = uPrev.python313Packages.overrideScope (
        pyFinal: pyPrev: {
          ibis-framework = pyPrev.ibis-framework.overrideAttrs (old: {
            doInstallCheck = false;
            pythonImportsCheck = [ ];
          });
        }
      );

      # openldap: test017-syncreplication-refresh is timing-flaky in the sandbox
      # (esp. on i686 multilib pulled in by unstable.lutris)
      openldap = uPrev.openldap.overrideAttrs (old: {
        doCheck = false;
      });

      harfbuzz = uPrev.harfbuzz.overrideAttrs (old: {
        patches =
          (old.patches or [ ])
          ++ uPrev.lib.optional (
            uPrev.stdenv.hostPlatform.isDarwin && old.version == "14.5.1"
          ) ./harfbuzz-harfbust-coretext.patch;
      });

      # gdal 3.13 test_zarr_read_simple_sharding + pdal 2.9.x-vs-gdal-3.13
      # overrides removed: the pin now ships gdal 3.13.1 (nixpkgs disables that
      # test itself under !useNetCDF, PR #540826) and pdal 2.10.2 (carries
      # PDAL/PDAL#4929 in-source). Re-applying the old pdal patch aborted with
      # "reversed (or previously applied) patch detected", breaking the
      # vtkPackages.pdal -> vtk -> opencv -> howdy chain.

      # vtk gdal-3.13 CSLConstList override removed for the same reason: the pin
      # now ships fix-gdal-3.13-const-conversion.patch in
      # pkgs/development/libraries/vtk/default.nix.

      pythonPackagesExtensions = uPrev.pythonPackagesExtensions ++ [
        (pyFinal: pyPrev: {
          # The first asynchronous save can outlast the test's fixed sleep under build load.
          valkey = pyPrev.valkey.overridePythonAttrs (old: {
            patches =
              (old.patches or [ ]) ++ uPrev.lib.optional (old.version == "6.1.1") ./valkey-wait-for-bgsave.patch;
          });

          # Remove these overrides once nixpkgs ships the fixed releases.
          urllib3 =
            if uPrev.lib.versionAtLeast pyPrev.urllib3.version "2.8.0" then
              pyPrev.urllib3
            else
              pyPrev.urllib3.overridePythonAttrs (old: {
                version = "2.8.0";
                src = old.src.override {
                  tag = "2.8.0";
                  hash = "sha256-/EABIEAZDr5936K5Utjlx0nsGHWsHoimqC6dGDuOJAo=";
                };
                build-system = old.build-system ++ [ pyFinal.setuptools-scm ];
              });

          multidict =
            if uPrev.lib.versionAtLeast pyPrev.multidict.version "6.9.1" then
              pyPrev.multidict
            else
              pyPrev.multidict.overridePythonAttrs (old: {
                version = "6.9.1";
                src = old.src.override {
                  tag = "v6.9.1";
                  hash = "sha256-Xe8n3Y8x5fOS+xme5pKJuiiU6y+oXosZLoEA1Rkp+Qw=";
                };
                # Leak tests invoke `python -m coverage` directly, not pytest-cov.
                nativeCheckInputs = old.nativeCheckInputs ++ [ pyFinal.coverage ];
              });

          # 0.9.7 is still the latest release. Quote template names as Python
          # literals to fix CVE-2026-119716 until upstream ships a fixed release.
          pybars3 = pyPrev.pybars3.overridePythonAttrs (old: {
            patches = (old.patches or [ ]) ++ [ ./pybars3-CVE-2026-119716.patch ];
            checkPhase = old.checkPhase + ''
              ${pyFinal.python.interpreter} ${./pybars3-security-test.py}
            '';
            meta = old.meta // {
              knownVulnerabilities =
                uPrev.lib.remove "CVE-2026-119716: Code Injection via Bracketed Path Segments"
                  (old.meta.knownVulnerabilities or [ ]);
            };
          });

          # face-recognition-models pkg_resources override removed: the pin now
          # carries nixpkgs PR #541758 (0001-use-importlib-resources.patch in
          # pkgs/development/python-modules/face-recognition), so re-applying
          # the same upstream commit aborted with "reversed (or previously
          # applied) patch detected", breaking howdy.

          # torch 2.12.0 wheels declare "setuptools<82" but nixpkgs ships
          # setuptools 82.0.1, so pythonRuntimeDepsCheckHook rejects the wheel.
          # Relax the bound. Remove once torch-bin does this upstream.
          torch-bin = pyPrev.torch-bin.overridePythonAttrs (
            old:
            {
              pythonRelaxDeps = (old.pythonRelaxDeps or [ ]) ++ [ "setuptools" ];
            }
            # macOS 27 beta's dyld rejects nixpkgs libffi's trampoline dylib
            # (chained-fixups metadata), so any ctypes closure — including
            # "import torch" — aborts. Skip the imports check so the system
            # still builds; torch stays runtime-broken on the beta OS until
            # NixOS/nixpkgs#541990 reaches our pins. That fix merged to
            # staging-next on 2026-07-15 (darwin-stdenv mass rebuild), so it
            # lands in the nixpkgs-unstable branch only once the staging
            # cycle completes (~1-2 weeks). It's in when this prints
            # "behind" or "identical" (still "diverged" = keep waiting):
            #   gh api repos/NixOS/nixpkgs/compare/nixpkgs-unstable...3f92b6968d747ef729ea147ec8baedf010e7e232 --jq .status
            # Then flake-update and remove both this and the torchvision-bin
            # override below.
            // uPrev.lib.optionalAttrs uPrev.stdenv.hostPlatform.isDarwin {
              pythonImportsCheck = [ ];
            }
          );

          # Same macOS 27 beta libffi issue: torchvision's imports check
          # pulls in torch and hits the same abort.
          torchvision-bin = pyPrev.torchvision-bin.overridePythonAttrs (
            old:
            uPrev.lib.optionalAttrs uPrev.stdenv.hostPlatform.isDarwin {
              pythonImportsCheck = [ ];
            }
          );
        })
      ];
    })
  ];
in
{
  inherit unstableOverlays;

  # This one contains whatever you want to overlay
  # You can change versions, add patches, set compilation flags, anything really.
  # https://nixos.wiki/wiki/Overlays
  modifications = final: prev: {
    # The launcher accepts 64-bit quotas but accounting stores unsigned ints.
    # NixOS's large session limits otherwise wrap to a 264 MiB byte budget.
    dbus-broker = prev.dbus-broker.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [ ./dbus-broker-saturate-quotas.patch ];
      # The launcher requires journald, which is absent in a build sandbox.
      # Exercise its real socket-activated protocol in a VM, not a mock broker.
      passthru = (old.passthru or { }) // {
        tests = (old.passthru.tests or { }) // {
          quotas = import ./dbus-broker-quota-vm.nix { pkgs = final; };
        };
      };
    });

    # nix-output-monitor 2.2.0 declares the GHC2024 language edition, and the
    # stable haskellPackages compiles it with ghc-9.6.7, which predates that
    # edition. It fails in configurePhase with "requires the following
    # languages which are not supported by ghc-9.6.7: GHC2024", it is not in
    # any binary cache, so any machine without a working copy already in its
    # store has to build it and hits the same wall.
    #
    # That made it erdtree's problem and not this workstation's: erdtree pulls
    # nom twice, directly from server-cli.nix and again through nh, and had no
    # cached copy. A nixpkgs bump did not help, because the compiler pairing is
    # what is wrong rather than the version.
    #
    # unstable builds the same 2.2.0 against ghc-9.10.3, which does support
    # GHC2024. Taken from there rather than pinned back to 2.1.8, since the
    # package is fine and only its compiler was wrong.
    nix-output-monitor = final.unstable.nix-output-monitor.override {
      extraComposeFunctions = [
        (final.unstable.haskell.lib.compose.overrideCabal (old: {
          patches = (old.patches or [ ]) ++ [ ./nom-dynamic-derivations.patch ];
        }))
      ];
    };

    # nixfmt 1.5.0 declares GHC2024 too and fails on stable the same way, which
    # breaks every host that installs it from stable (erdtree via
    # server-cli.nix). Same fix, for the same reason.
    nixfmt = final.unstable.nixfmt;

    # typst (the Haskell library, a pandoc dependency) has a test suite with
    # one-second wall-clock deadlines. Under a large rebuild it loses that race
    # against the machine's own build load and fails on TIMEOUT rather than on
    # anything typst did: 25 of 1033, every one of them "Timed out after 1s",
    # while ~590 other derivations were compiling alongside it.
    #
    # So the result depends on how busy the host is, which makes it a coin flip
    # rather than a check. Same reasoning as the openldap override above, and
    # it is a dependency of pandoc rather than something developed here, so its
    # tests are upstream's to run.
    haskellPackages = prev.haskellPackages.override {
      overrides =
        _hFinal: hPrev:
        {
          typst = prev.haskell.lib.compose.dontCheck hPrev.typst;
        }
        # Parallel Haddock jobs have hung with GHC 9.6.7 on erdtree and
        # GHC 9.10.3 on elphael (servant-client with -j6). A trailing -j1
        # wins over the builder's -j$NIX_BUILD_CORES without serializing
        # compilation or dropping documentation. Keep until parallel
        # Haddock is verified to finish with a newer compiler.
        //
          prev.lib.genAttrs
            [
              "crypton-connection"
              "crypton-x509-store"
              "djot"
              "fsnotify"
              "hslua-cli"
              "hslua-typing"
              "servant"
              "servant-client"
              "skylighting"
              "wai-cors"
            ]
            (
              name:
              prev.haskell.lib.overrideCabal hPrev.${name} (old: {
                haddockFlags = (old.haddockFlags or [ ]) ++ [ "--haddock-option=-j1" ];
              })
            );
    };

    # SunFounder robotics Python libs for the crawler (Robot HAT / PiCrawler).
    # Added to the python package set so they resolve via python3.withPackages.
    pythonPackagesExtensions = prev.pythonPackagesExtensions ++ [
      (pyFinal: _pyPrev: {
        robot-hat = pyFinal.callPackage ../../_pkgs/sunfounder/robot-hat.nix { };
        sunfounder-controller = pyFinal.callPackage ../../_pkgs/sunfounder/sunfounder-controller.nix { };
        picrawler = pyFinal.callPackage ../../_pkgs/sunfounder/picrawler.nix { };
      })
    ];

    # direnv: fish integration test gets SIGKILL in the nix sandbox
    direnv = prev.direnv.overrideAttrs (old: {
      doCheck = false;
    });

    # openldap: test017-syncreplication-refresh is timing-flaky in the sandbox
    # (hardcoded 7s sleep waiting for syncrepl convergence)
    openldap = prev.openldap.overrideAttrs (old: {
      doCheck = false;
    });

    # xdg-desktop-portal: integration/inhibit::test_monitor and integration/usb
    # flake in the sandbox (dbus signal timing + missing USB devices) despite
    # XDP_TEST_IN_CI=1 already filtering known flakes upstream.
    xdg-desktop-portal = prev.xdg-desktop-portal.overrideAttrs (old: {
      doCheck = false;
    });

    # pipenv 2025.0.4 ships its sphinx docs/ (with conf.py) and benchmarks/
    # trees into site-packages, colliding with other Python envs in
    # home-manager-path's buildEnv merge.
    pipenv = prev.pipenv.overrideAttrs (old: {
      postFixup = (old.postFixup or "") + ''
        rm -rf "$out"/lib/python*/site-packages/docs
        rm -rf "$out"/lib/python*/site-packages/benchmarks
      '';
    });

    # Force freerdp to use ffmpeg for H.264 instead of broken openh264
    freerdp = prev.freerdp.override { openh264 = null; };

    howdy = prev.howdy.overrideAttrs (oldAttrs: {
      patches = (oldAttrs.patches or [ ]) ++ [
        (final.fetchpatch {
          url = "https://patch-diff.githubusercontent.com/raw/NixOS/nixpkgs/pull/216245.patch";
          hash = "sha256-0N8xyCConfOfCNzSnoCHGlCSv6GQfpUQIwb/W5eQA0U=";
        })
      ];
    });
  };

  # Dependency patches above consume unstable internally. Reuse the provider's
  # value rather than importing a new package set for every stable fixpoint.
  unstable-packages = final: _prev: {
    unstable = packageSets.${final.stdenv.hostPlatform.system}.unstable;
  };

  # tinygrad with ROCm/CUDA/OpenCL support
  tinygrad-packages = inputs.tinygrad-nix.overlays.default;

  # affinity-nix (Affinity Photo/Designer/Publisher via wine)
  affinity-packages = inputs.affinity-nix.overlays.default;

}
