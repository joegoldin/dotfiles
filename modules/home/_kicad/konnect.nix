# KiCad PCM addon for Konnect (github.com/mixelpixx/Konnect), built the way
# nixpkgs builds kicadAddons.kikit: the derivation produces the PCM zip at
# $out/${addonPath}, and `kicad.override { addons = [ ... ]; }` unpacks it into
# the wrapper's stock data path.
#
# `addonPath` and `python3` are supplied by kicad.callPackage, and kicad
# re-`override`s both when it takes the addon, so they must stay in the
# signature even where they are unused here.
{
  lib,
  stdenv,
  stdenvNoCC,
  fetchFromGitHub,
  rustPlatform,
  aws-lc,
  sqlite,
  cmake,
  pkg-config,
  protobuf,
  zip,
  strip-nondeterminism,
  python3,
  addonPath,
}:
let
  version = "0.13.0";

  src = fetchFromGitHub {
    owner = "mixelpixx";
    repo = "Konnect";
    tag = "v${version}";
    hash = "sha256-8grXUwq5L25TFBSylB36yAaEPfNV7dos9kf+1UH6xDg=";
  };

  konnect = rustPlatform.buildRustPackage {
    pname = "konnect";
    inherit version src;

    # Refresh the HTTP/TLS stack used for component-data downloads.
    cargoPatches = [ ./konnect-network-lock.patch ];
    cargoHash = "sha256-NvN60GsrXqSVT7rXDRyTeSG7YT7cx7pueOjm4aoO4Mg=";

    # LCSC requires a User-Agent and now returns the URL in pdfUrl.
    postPatch = ''
      substituteInPlace crates/konnect-core/src/tools/integration.rs \
        --replace-fail 'client.get(url).send()' \
          'client.get(url).header("User-Agent", "Konnect/${version}").send()' \
        --replace-fail '.pointer("/result/dataManualUrl")' \
          '.pointer("/result/pdfUrl").filter(|v| v.is_string()).or_else(|| json_resp.pointer("/result/dataManualUrl"))'
    '';

    nativeBuildInputs = [
      cmake
      pkg-config
      protobuf
    ];

    # The Cargo setup hook requires system libraries for aws-lc-sys and rusqlite.
    buildInputs = [
      aws-lc
      sqlite
    ];

    PROTOC = "${protobuf}/bin/protoc";
    PROTOC_INCLUDE = "${protobuf}/include";

    cargoBuildFlags = [
      "-p"
      "konnect"
      "--bin"
      "konnect"
    ];

    # Only the MCP server binary is packaged into the addon; the workspace's
    # protocol tests spawn extra crates that are not built here.
    doCheck = false;

    meta.mainProgram = "konnect";
  };

  platform = if stdenv.hostPlatform.isDarwin then "macos" else "linux";
in
stdenvNoCC.mkDerivation {
  pname = "kicadaddon-konnect";
  inherit version src;

  nativeBuildInputs = [
    python3
    zip
    strip-nondeterminism
  ];

  buildPhase = ''
    runHook preBuild

    patchShebangs packaging/build-pcm.sh
    packaging/build-pcm.sh \
      --version ${lib.head (lib.splitString "-" version)} \
      --binary ${lib.getExe konnect} \
      --platform ${platform} \
      --out dist
    strip-nondeterminism --type zip dist/*.zip

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    mkdir $out
    mv dist/*.zip $out/${addonPath}

    runHook postInstall
  '';

  # The same server binary the addon bundles, for wiring MCP clients up to
  # `konnect` on PATH instead of a path inside the unpacked addon.
  passthru = { inherit konnect; };

  meta = {
    description = "KiCad addon exposing the board to AI assistants over MCP";
    homepage = "https://github.com/mixelpixx/Konnect";
    license = lib.licenses.agpl3Only;
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
  };
}
