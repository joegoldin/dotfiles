{
  lib,
  stdenv,
  buildGoModule,
  fetchFromGitHub,
  makeWrapper,
  ddcutil,
  m1ddc,
}:
buildGoModule (finalAttrs: {
  pname = "monmux";
  version = "0.9.2-unstable-2026-12-03";

  # dotfiles/monmux combines upstream PRs #113 and #114 until a release includes both.
  src = fetchFromGitHub {
    owner = "joegoldin";
    repo = "monmux";
    rev = "c10f08f9588a4e20157789e1d6a0e3e3603015fa";
    hash = "sha256-bfFg9CHCD72UGi+TwTOjugXddxQhW3v8KFeF7FLk4ok=";
  };

  passthru.dotfilesUpdateArgs = [ "--version=branch=dotfiles/monmux" ];

  vendorHash = "sha256-komX1AmHt2NoF1x6xsNa2RFkfVzOXfYEMPhT0zwMxjw=";
  subPackages = [ "cmd/monmux" ];

  ldflags = [
    "-s"
    "-w"
    "-X main.version=v${finalAttrs.version}"
  ];

  nativeBuildInputs = [ makeWrapper ];

  postInstall = ''
    wrapProgram "$out/bin/monmux" \
      --prefix PATH : ${lib.makeBinPath [ (if stdenv.hostPlatform.isDarwin then m1ddc else ddcutil) ]}
  '';

  meta = {
    description = "Switch inputs on supported monitors via DDC/CI";
    homepage = "https://github.com/leinardi/monmux";
    license = lib.licenses.asl20;
    mainProgram = "monmux";
    platforms = lib.platforms.linux ++ [ "aarch64-darwin" ];
  };
})
