{ inputs, lib, ... }:
let
  hosts = inputs.self.nixosConfigurations;
  encrypted = [
    "elphael"
    "erdtree"
    "farum-azula"
    "melina"
    "siofra"
    "volcano-manor"
  ];
  valid =
    name:
    let
      cfg = hosts.${name}.config;
      initrd = cfg.boot.initrd;
      node = "${name}-unlock";
      ssh = initrd.network.ssh;
      lines = lib.splitString "\n" initrd.systemd.contents."/etc/ssh/sshd_config".text;
      serve = initrd.systemd.services.tailscale-unlock-serve.script;
    in
    initrd.luks.devices != { }
    && cfg.boot.loader.supportsInitrdSecrets
    && ssh.port == 222
    && ssh.authorizedKeys != [ ]
    && ssh.hostKeys == [ "/etc/secrets/initrd/${node}_ed25519_key" ]
    && lib.filter (lib.hasPrefix "ListenAddress ") lines == [ "ListenAddress 127.0.0.1" ]
    && lib.elem "PasswordAuthentication no" lines
    && lib.hasInfix "--hostname=${node} --advertise-tags=tag:ssh-in-only" serve
    && lib.hasInfix "serve --bg --yes --tcp=222 tcp://127.0.0.1:222" serve
    && (
      if name == "volcano-manor" then
        initrd.secrets."/var/lib/tailscale" == "/etc/secrets/initrd/${node}"
      else
        initrd.secrets."/var/lib/tailscale/tailscaled.state" == "/etc/secrets/initrd/${node}.state"
    );
in
{
  perSystem = { pkgs, ... }: {
    checks.tailnet-unlock =
      assert lib.all valid encrypted;
      pkgs.runCommand "tailnet-unlock-checks" { } "touch $out";
  };
}
