# `unlock` — a short alias for `systemd-tty-ask-password-agent` in the initrd SSH
# shell (the command that answers the LUKS passphrase prompt on the encrypted
# servers). Imported into every host via den.default.nixos; only add the
# command on hosts that build an initrd.
{ config, lib, ... }:
{
  boot.initrd.systemd.extraBin.unlock = lib.mkIf config.boot.initrd.enable (
    lib.getExe' config.boot.initrd.systemd.package "systemd-tty-ask-password-agent"
  );
}
