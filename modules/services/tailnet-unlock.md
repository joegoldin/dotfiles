# Unlock an encrypted Linux host over Tailscale

Elphael, erdtree, farum-azula, melina, siofra and volcano-manor include `den.aspects.tailnet-unlock`. The initrd boots a separate userspace node named `<host>-unlock`. Tailscale Serve forwards TCP 222 to an OpenSSH listener on loopback. No public DNS, Funnel, LAN SSH listener, stage-2 Tailscale state or reusable auth token is needed. Once root is unlocked, the initrd node goes offline and the normal hostname takes over.

## Enroll an existing host before changing its boot generation

On the target, from a checkout with these changes and access to the locked flake inputs (erdtree shown):

```fish
nix build .#nixosConfigurations.erdtree.config.system.build.tailnetUnlockEnroll --out-link /tmp/erdtree-unlock-enroll
sudo /tmp/erdtree-unlock-enroll/bin/erdtree-unlock-enroll
```

Substitute the host name in both commands for each new node. Elphael keeps its existing files and needs no re-enrollment. The helper uses a temporary socket and does not log the running OS out. Follow the login URL, approve the node if required, and check the machine name and key expiry in Tailscale. Give it **only `tag:ssh-in-only`**. Do not copy Hydra, cache, or full-access tags from the normal machine. The policy must let a trusted client reach TCP 222 but not let the unlock node initiate connections to other devices.

Verify the dedicated host key's fingerprint on the running target before the first connection:

```fish
sudo ssh-keygen -lf /etc/secrets/initrd/erdtree-unlock_ed25519_key
```

Then install the new boot generation on the **target**, keeping the previous one. With independent console/KVM access and a maintenance window, reboot. From a full-access workstation with the updated SSH client config:

```fish
ssh erdtree-unlock
unlock
```

Without the client config, use `ssh -p 222 root@erdtree-unlock`. Check the fingerprint and enter the disk passphrase in the SSH session, not at a Tailscale prompt. Confirm the normal node returns. Test one host before rolling out the others. If DHCP, DNS, outbound Tailscale connectivity or enrollment fails, use the console; these initrds do not fall back to public SSH. Use wired Ethernet, not a desktop Wi-Fi profile.

## Reinstalls and recovery

The encrypted-server `just deploy-*` recipes require `UNLOCK_SECRETS_DIR` to point at a secure copy of the **target's** `/etc/secrets/initrd`, containing `<host>-unlock.state` and `<host>-unlock_ed25519_key`. Stage these from an existing enrollment before reinstalling. For a new machine, run its enrollment helper on a trusted Linux provisioning environment of the target architecture first; never run two copies of the same node at once. Use a root-only directory outside Git and the Nix store. An absent or empty file aborts staging before disk installation. Volcano-manor's offline installer instead creates its own key and an empty state directory: the first unlock is at the local console. Enroll it on the installed OS and install the boot generation again to enable remote unlock.

The bootloader copies credentials into the **unencrypted boot partition**. Physical access to it can expose the dedicated SSH host key and the tailnet node identity, not the disk passphrase. Store no other secrets in the node's state directory. Reinstall the boot generation after rotating credentials; old generations/backups can retain them. Revoke the unlock node separately if needed.
