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
  version = "0.9.2";

  src = fetchFromGitHub {
    owner = "leinardi";
    repo = "monmux";
    tag = "v${finalAttrs.version}";
    hash = "sha256-PFukFHF3QgKdnm07cDc5J4TSf4Eozd6cuDt+9aj5yFw=";
  };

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
