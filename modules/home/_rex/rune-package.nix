{
  lib,
  rustPlatform,
  writeText,
}:
package:
package.override {
  rustPlatform = rustPlatform // {
    buildRustPackage =
      args:
      let
        lock = builtins.readFile args.cargoLock.lockFile;
        affected = builtins.filter (
          crate: crate.name == "url" && lib.versionOlder crate.version "2.5.9"
        ) (builtins.fromTOML lock).package;
        entry = name: version: checksum: ''
          name = "${name}"
          version = "${version}"
          source = "registry+https://github.com/rust-lang/crates.io-index"
          checksum = "${checksum}"
        '';
        before = [
          (entry "url" "2.5.8" "ff67a8a4397373c3ef660812acab3268222035010ab8680ec4215f38ba3d0eed")
          (entry "form_urlencoded" "1.2.2" "cb4cb245038516f5f85277875cdaa4f7d2c9a0fa0468de06ed190163b1581fcf")
        ];
        after = [
          (entry "url" "2.5.9" "f00cd2407bb42c0ef17be88d4cf020f5cceffd121665bac9b8b9493a369b3b1a")
          (entry "form_urlencoded" "1.2.3" "afa489199eaffb1211795df1c6236ce1ad0d41a6fa45250add73e3b02420f06e")
        ];
        # Use the same lock for importCargoLock and Cargo's --locked build.
        patchedLock = lib.replaceStrings before after lock;
      in
      rustPlatform.buildRustPackage (
        if affected == [ ] then
          args
        else if
          map (crate: crate.version) affected == [ "2.5.8" ]
          && lib.all (entry: lib.hasInfix entry lock) before
        then
          args
          // {
            cargoLock = removeAttrs args.cargoLock [ "lockFile" ] // {
              lockFileContents = patchedLock;
            };
            postPatch = (args.postPatch or "") + ''
              cp ${writeText "rex-rune-Cargo.lock" patchedLock} Cargo.lock
            '';
          }
        else
          throw "Rex Rune's Cargo.lock changed; refresh the RUSTSEC-2026-0592 dependency override"
      );
  };
}
