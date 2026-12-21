set script-interpreter := ["bash", "modules/nix/_recipe-status.sh"]

[private]
default: system-info
    @just --list

# Show architecture and OS for this machine
system-info:
    @echo "🖥️  This is an {{ arch() }} machine on {{ os() }}"

with_github_auth := "bash modules/nix/_with-github-auth.sh"

# ── Build & activate (this machine) ──────────────────────────────────────
# build = build only, boot = activate at next boot, switch = activate now.
# All three resolve the host from arch/hostname and run through _nh-os.

# Build the system closure without activating
[linux]
build *args="": (_nh-os "build" args)

# Build and set as the bootloader default (takes effect next reboot)
[linux]
boot *args="": (_nh-os "boot" args)

# Build and activate immediately
[linux]
switch *args="": (_nh-os "switch" args)

# Build nix-darwin without activating it
[macos]
build *args="": (_nh-darwin "build" args)

[macos]
boot *args="":
    @echo "❌  nix-darwin has no boot activation; use just build or just switch"
    @exit 1

# Build and activate immediately
[macos]
switch *args="": (_nh-darwin "switch" args)

[private]
[linux]
[positional-arguments]
[script]
_nh-os action *args="": system-info _check-maintenance
    if [ "{{ arch() }}" = "aarch64" ]; then
      host=farum-azula
    else
      # Match old + new hostnames so the first switch (before a box adopts its
      # renamed hostName) still builds the right config.
      case "$(hostname)" in
        malenia | joe-steamdeck)        host=malenia ;;
        volcano-manor | office-pc)      host=volcano-manor ;;
        rennala | racknerd-cloud-agent) host=rennala ;;
        dectus | cloud-proxy)           host=dectus ;;
        *)                              host=elphael ;; # elphael / joe-desktop
      esac
    fi
    case "{{ action }}" in
      build) echo "🔨  Building NixOS for $host 🐧 (no activation)..." ;;
      switch) echo "🔨  Building NixOS for $host 🐧 and switching now..." ;;
      boot) echo "🔨  Building NixOS for $host 🐧 (activates at next boot)..." ;;
    esac
    just _show-build-prediction "$host"
    start=$(date +%s)
    [ -n "{{ args }}" ] && echo "📦  Extra nh args: {{ args }}"
    flake=.
    update_lock=false
    for arg in {{ args }}; do
      case "$arg" in
        -u | --update | -U | --update-input | --update-input=* | --recreate-lock-file | --commit-lock-file)
          update_lock=true ;;
      esac
    done
    if ! "$update_lock"; then
      # Materialize the tracked checkout before evaluation; another edit must
      # not change the source after Nix has hashed it.
      snapshot_dir=$(mktemp -d) || exit 1
      trap 'rm -rf -- "$snapshot_dir"' EXIT
      set -o pipefail
      if ! snapshot=$({{ with_github_auth }} nix flake prefetch --json --out-link "$snapshot_dir/source" . | jq -er .storePath); then
        just _finish-build "$host" "$start" 1
        exit 1
      fi
      flake="path:$snapshot"
    fi
    {{ with_github_auth }} nh os {{ action }} "$flake" -H "$host" --accept-flake-config {{ args }}
    just _finish-build "$host" "$start" $?

[private]
[macos]
[positional-arguments]
[script]
_nh-darwin action *args="": system-info _check-maintenance
    # The Mac keeps its factory hostname (Joes-MacBook-Pro), so resolve the
    # darwinConfigurations name explicitly instead of letting nh fall back to
    # hostname.
    host=torrent
    case "{{ action }}" in
      build) echo "🔨  Building nix-darwin for $host 🍎 (no activation)..." ;;
      switch) echo "🔨  Building nix-darwin for $host 🍎 and switching now..." ;;
    esac
    just _show-build-prediction "darwin"
    start=$(date +%s)
    set -- {{ args }}
    (( $# )) && echo "📦  Extra nh args: $*"
    {{ with_github_auth }} nh darwin {{ action }} . -H "$host" --accept-flake-config "$@"
    just _finish-build "darwin" "$start" $?

# ── Remote rebuilds (existing hosts) ──────────────────────────────────────
# Use tailnet names for enrolled hosts; SSH users come from dotfiles-secrets.

# Build and switch on each cloud host in sequence
[unix]
build-to-all: build-to-erdtree build-to-siofra build-to-rennala build-to-dectus build-to-farum-azula

# Build and switch on dectus (pass --local to build here)
[unix]
[script]
build-to-dectus local="":
    set -euo pipefail
    SSH_USER=$(just _secret-domain sshUser)
    # Default: build in place on the box. --local: build here (omit --build-host;
    # localhost would ssh to :22).
    BUILD_HOST_ARGS=(--build-host "$SSH_USER@dectus")
    if [ "{{ local }}" = "--local" ]; then
      BUILD_HOST_ARGS=()
      echo "🔨  Building NixOS locally, then switching dectus 🛗..."
    else
      echo "🔨  Building and switching NixOS on dectus 🛗..."
    fi
    {{ with_github_auth }} nh os switch . -H dectus --target-host "$SSH_USER@dectus" "${BUILD_HOST_ARGS[@]}" --elevation-strategy passwordless --accept-flake-config
    echo "✅  Switched dectus to the new NixOS configuration."

# Build and switch on rennala (pass --local to build here)
[unix]
[script]
build-to-rennala local="":
    set -euo pipefail
    SSH_DOMAIN=$(just _secret-domain rennalaSshDomain)
    SSH_USER=$(just _secret-domain sshUser)
    # Default: build in place on the box. --local: build here (omit --build-host;
    # localhost would ssh to :22).
    BUILD_HOST_ARGS=(--build-host "$SSH_USER@$SSH_DOMAIN")
    if [ "{{ local }}" = "--local" ]; then
      BUILD_HOST_ARGS=()
      echo "🔨  Building NixOS locally, then switching rennala 🌙..."
    else
      echo "🔨  Building and switching NixOS on rennala 🌙..."
    fi
    {{ with_github_auth }} nh os switch . -H rennala --target-host "$SSH_USER@$SSH_DOMAIN" "${BUILD_HOST_ARGS[@]}" --elevation-strategy passwordless --accept-flake-config --fallback
    echo "✅  Switched rennala to the new NixOS configuration."

# Rebuild farum-azula (aarch64, Oracle ARM). Default builds ON the box. On an
# Apple-Silicon Mac, `--local` builds here instead: aarch64-linux offloads to
# the virby linux builder (native ARM under HVF), which is fast and correct —
# unlike x86_64 hosts, where cross-building aarch64 goes through QEMU emulation
# and segfaults on large C builds (e.g. openldap), hence the default stays remote.

# Build and switch on farum-azula (pass --local to build here)
[unix]
[script]
build-to-farum-azula local="":
    set -euo pipefail
    SSH_USER=$(just _secret-domain sshUser)
    # Default: build on the box (--build-host = target). --local: build here —
    # OMIT --build-host so nh builds in-process on the Mac
    # (aarch64-linux offloads to virby, HVF-accelerated), then copies the result
    # over. (--build-host localhost would instead ssh to localhost:22.)
    BUILD_HOST=(--build-host "$SSH_USER@farum-azula")
    if [ {{ quote(local) }} = "--local" ]; then
      BUILD_HOST=()
      echo "🔨  Building NixOS locally, then switching farum-azula 🐉..."
    else
      echo "🔨  Building and switching NixOS on farum-azula 🐉..."
    fi
    {{ with_github_auth }} nh os switch . -H farum-azula \
      --target-host "$SSH_USER@farum-azula" \
      "${BUILD_HOST[@]}" \
      --elevation-strategy passwordless --accept-flake-config
    echo "✅  Switched farum-azula to the new NixOS configuration."

# Build locally using only cache.nixos.org and switch erdtree
[unix]
[script]
build-to-erdtree-skip-cache:
    set -euo pipefail
    echo "🔨  Building NixOS locally using only cache.nixos.org, then switching erdtree 🌳..."
    SSH_USER=$(just _secret-domain sshUser)
    {{ with_github_auth }} nh os switch . -H erdtree --target-host "$SSH_USER@erdtree" \
      --elevation-strategy passwordless --accept-flake-config -- \
      --option substituters https://cache.nixos.org --option extra-substituters ''
    echo "✅  Switched erdtree to the new NixOS configuration."

# Build and switch on erdtree (pass --local to build here)
[unix]
[script]
build-to-erdtree local="":
    set -euo pipefail
    SSH_USER=$(just _secret-domain sshUser)
    # Default: build in place on the box (native x86_64, 32 cores — beats
    # building on the Mac, where x86_64-linux runs emulated under virby).
    # --local: build here instead (omit --build-host; localhost would ssh to :22).
    BUILD_HOST_ARGS=(--build-host "$SSH_USER@erdtree")
    if [ "{{ local }}" = "--local" ]; then
      BUILD_HOST_ARGS=()
      echo "🔨  Building NixOS locally, then switching erdtree 🌳..."
    else
      echo "🔨  Building and switching NixOS on erdtree 🌳..."
    fi
    {{ with_github_auth }} nh os switch . -H erdtree --target-host "$SSH_USER@erdtree" "${BUILD_HOST_ARGS[@]}" --elevation-strategy passwordless --accept-flake-config
    echo "✅  Switched erdtree to the new NixOS configuration."

# Build and switch on siofra (pass --local to build here)
[unix]
[script]
build-to-siofra local="":
    set -euo pipefail
    SSH_USER=$(just _secret-domain sshUser)
    # Default: build in place on the box. --local: build here (omit --build-host;
    # localhost would ssh to :22). Use --local if the small VPS can't build.
    BUILD_HOST_ARGS=(--build-host "$SSH_USER@siofra")
    if [ "{{ local }}" = "--local" ]; then
      BUILD_HOST_ARGS=()
      echo "🔨  Building NixOS locally, then switching siofra 🌊..."
    else
      echo "🔨  Building and switching NixOS on siofra 🌊..."
    fi
    {{ with_github_auth }} nh os switch . -H siofra --target-host "$SSH_USER@siofra" "${BUILD_HOST_ARGS[@]}" --elevation-strategy passwordless --accept-flake-config
    echo "✅  Switched siofra to the new NixOS configuration."

# Switch melina (home-automation box) over SSH (defaults to its LAN
# IP; sshd listens on 222 — :22 on the tailnet is Tailscale SSH)

# Build locally and switch melina over SSH (LAN address and port by default)
[unix]
[script]
build-to-melina host="192.168.0.236" port="222":
    set -euo pipefail
    echo "🔨  Building NixOS locally, then switching melina 🏡 ({{ host }}:{{ port }})..."
    SSH_USER=$(just _secret-domain sshUser)
    export NIX_SSHOPTS="-p {{ port }}"
    {{ with_github_auth }} nh os switch . -H melina --target-host "$SSH_USER@{{ host }}" --elevation-strategy passwordless --accept-flake-config
    echo "✅  Switched melina to the new NixOS configuration."

# Build for malenia on erdtree and switch now or use --boot-only for the next reboot (optional IP)
[unix]
[arg("deck", long="deck", value="yes", help="Build on the Steam Deck instead of erdtree")]
[arg("local", long="local", value="yes", help="Build here instead of on erdtree")]
[arg("boot_only", long="boot-only", value="yes", help="Set the next boot default without switching the running system")]
[arg("keep_going", long="keep-going", value="yes", help="Keep building independent packages after a build failure")]
[script]
build-to-malenia $host="malenia" $deck="no" $local="no" $boot_only="no" $keep_going="no":
    set -euo pipefail
    if [ "$deck" = "yes" ] && [ "$local" = "yes" ]; then
      echo "Choose either --deck or --local, not both." >&2
      exit 2
    fi
    target="malenia 🎮"
    if [ "$host" != malenia ]; then
      target+=" ($host)"
    fi
    SSH_USER=$(just _secret-domain sshUser)
    SSH_TARGET="$SSH_USER@$host"
    NH_ARGS=(--target-host "$SSH_TARGET")
    if [ "$deck" = "yes" ]; then
      NH_ARGS+=(--build-host "$SSH_TARGET")
      builder="on $target"
    elif [ "$local" = "no" ]; then
      NH_ARGS+=(--build-host "$SSH_USER@erdtree")
      builder="on erdtree 🌳"
    else
      builder="locally"
    fi
    if [ "$keep_going" = "yes" ]; then
      NH_ARGS+=(--keep-going)
    fi
    action=switch
    if [ "$boot_only" = "yes" ]; then
      action=boot
    fi
    echo "🔨  Building NixOS $builder for $target (nh os $action)..."
    {{ with_github_auth }} nh os "$action" . -H malenia "${NH_ARGS[@]}" \
      --elevation-strategy "$(command -v sudo)" --accept-flake-config
    if [ "$action" = boot ]; then
      echo "✅  Malenia will use the new NixOS configuration on next boot."
    else
      echo "✅  Switched malenia to the new NixOS configuration."
    fi

# Switch scarab (Pi) over SSH via nh.
# Builds locally — aarch64 offloads to the virby linux builder — then copies the
# closure to the Pi and switches. Deploys as the `joe` user (root ssh login is
# disabled); joe has passwordless sudo, hence --elevation-strategy passwordless.
# Pass an IP if scarab.local won't resolve (e.g. just build-to-scarab
# 192.168.0.18). --fallback + http2=false dodge the attic cache's flaky
# NARs/HTTP2 the way build-scarab-image does.

# Build locally and switch scarab over SSH (pass an IP if scarab.local fails)
[unix]
[script]
build-to-scarab host="scarab.local" user="joe":
    set -euo pipefail
    echo "🔨  Building NixOS locally, then switching scarab 🕷️ ({{ user }}@{{ host }})..."
    nix_github_auth_config='http2 = false' {{ with_github_auth }} nh os switch . -H scarab --target-host "{{ user }}@{{ host }}" --elevation-strategy passwordless --accept-flake-config --fallback
    echo "✅  Switched scarab to the new NixOS configuration. Reboot if the kernel or an overlay changed."

# ── Bootstrap (first deploy onto a fresh machine) ─────────────────────────

# Install NixOS onto a fresh rennala VPS via nixos-anywhere
[unix]
[script]
deploy-rennala IP:
    set -eo pipefail
    echo "🚀  Deploying Nix config to rennala VPS..."
    , nixos-anywhere --flake .#rennala --build-on local joe@{{ IP }}
    echo "✅  Deployed to rennala VPS!"

# Install NixOS onto a fresh dectus VPS via nixos-anywhere
[unix]
[script]
deploy-dectus IP USER="ubuntu":
    set -eo pipefail
    echo "🚀  Deploying Nix config to dectus VPS..."
    , nixos-anywhere --flake .#dectus --build-on local {{ USER }}@{{ IP }}
    echo "✅  Deployed to dectus VPS!"

# For encrypted servers, UNLOCK_SECRETS_DIR points at a securely staged copy
# of that target's enrolled /etc/secrets/initrd (see modules/services/tailnet-unlock/default.nix).
# Require the state before running the destructive installer.
# erdtree is a Dell w/ a Broadcom BCM57800 NIC: the stock nixos-anywhere kexec
# image lacks bnx2x firmware, so the installer boots but never gets network
# (deploy hangs polling :22). We build our own kexec image (26.05 + all
# redistributable firmware + bnx2x/megaraid_sas) and pass it via --kexec.
[unix]
[script]
deploy-erdtree IP USER="root":
    set -euo pipefail
    echo "🚀  Deploying encrypted NixOS to erdtree 🌳 ..."
    TMP=$(mktemp -d); trap "rm -rf \"$TMP\"" EXIT
    install -d "$TMP/extra/etc/ssh"; install -d -m 700 "$TMP/extra/etc/secrets/initrd"
    ssh-keygen -t ed25519 -N "" -C erdtree -f "$TMP/extra/etc/ssh/ssh_host_ed25519_key" >/dev/null
    just _stage-unlock erdtree "$TMP/extra/etc/secrets/initrd"
    echo "🔑  erdtree host key (add to keys.nix as erdtree, then rekey):"; cat "$TMP/extra/etc/ssh/ssh_host_ed25519_key.pub"
    echo "🧩  Building custom kexec image (bnx2x + megaraid_sas + firmware)..."
    KEXEC_OUT=$({{ with_github_auth }} nix build --no-link --print-out-paths --impure --accept-flake-config --expr '
      let
        flake = builtins.getFlake (toString ./.);
        images = builtins.getFlake "github:nix-community/nixos-images";
        nixpkgs = flake.inputs.nixpkgs;
        lib = nixpkgs.lib;
        system = "x86_64-linux";
      in (nixpkgs.legacyPackages.${system}.nixos [
        images.nixosModules.kexec-installer
        images.nixosModules.noninteractive
        # The installer modules force enableRedistributableFirmware OFF (small
        # image), so a plain `true` loses — mkForce it back on. firmwareCompression
        # = "none" ships the blobs UNCOMPRESSED (bnx2x-e2-*.fw), so the kernel does
        # not depend on fw-loader xz/zstd support to load the BCM57800 firmware.
        { hardware.enableRedistributableFirmware = lib.mkForce true;
          hardware.firmwareCompression = lib.mkForce "none";
          boot.initrd.availableKernelModules = [ "bnx2x" "megaraid_sas" ];
          boot.kernelModules = [ "bnx2x" ]; }
      ]).config.system.build.kexecInstallerTarball')
    KEXEC_TAR=$(echo "$KEXEC_OUT"/*.tar.gz)
    echo "🧩  kexec image: $KEXEC_TAR"
    while :; do
      read -rsp "LUKS passphrase for erdtree: " PASS; echo
      read -rsp "Confirm passphrase: " PASS2; echo
      if [ -z "$PASS" ]; then echo "  ✗ empty passphrase — try again"; continue; fi
      if [ "$PASS" = "$PASS2" ]; then break; fi
      echo "  ✗ passphrases did not match — try again"
    done
    printf %s "$PASS" > "$TMP/luks.key"; chmod 600 "$TMP/luks.key"
    {{ with_github_auth }} , nixos-anywhere \
      --kexec "$KEXEC_TAR" \
      --generate-hardware-config nixos-generate-config ./modules/hosts/erdtree/_hardware-configuration.nix \
      --disk-encryption-keys /tmp/luks.key "$TMP/luks.key" \
      --extra-files "$TMP/extra" \
      --flake .#erdtree --build-on local {{ USER }}@{{ IP }}
    echo "✅  Deployed erdtree! Unlock on boot: ssh erdtree-unlock"

# Encrypted first-install for siofra (see deploy-erdtree for details).
[unix]
[script]
deploy-siofra IP USER="root":
    set -euo pipefail
    echo "🚀  Deploying encrypted NixOS to siofra 🌊 ..."
    TMP=$(mktemp -d); trap "rm -rf \"$TMP\"" EXIT
    install -d "$TMP/extra/etc/ssh"; install -d -m 700 "$TMP/extra/etc/secrets/initrd"
    ssh-keygen -t ed25519 -N "" -C siofra -f "$TMP/extra/etc/ssh/ssh_host_ed25519_key" >/dev/null
    just _stage-unlock siofra "$TMP/extra/etc/secrets/initrd"
    echo "🔑  siofra host key (add to keys.nix as siofra, then rekey):"; cat "$TMP/extra/etc/ssh/ssh_host_ed25519_key.pub"
    while :; do
      read -rsp "LUKS passphrase for siofra: " PASS; echo
      read -rsp "Confirm passphrase: " PASS2; echo
      if [ -z "$PASS" ]; then echo "  ✗ empty passphrase — try again"; continue; fi
      if [ "$PASS" = "$PASS2" ]; then break; fi
      echo "  ✗ passphrases did not match — try again"
    done
    printf %s "$PASS" > "$TMP/luks.key"; chmod 600 "$TMP/luks.key"
    , nixos-anywhere \
      --generate-hardware-config nixos-generate-config ./modules/hosts/siofra/_hardware-configuration.nix \
      --disk-encryption-keys /tmp/luks.key "$TMP/luks.key" \
      --extra-files "$TMP/extra" \
      --flake .#siofra --build-on local {{ USER }}@{{ IP }}
    echo "✅  Deployed siofra! Unlock on boot: ssh siofra-unlock"

# Encrypted first-install of the mini-PC (melina) via nixos-anywhere: generates
# the host SSH key, prompts twice for the LUKS passphrase, captures real hardware.
# Back up + VERIFY the Home Assistant data OFF-box first — this WIPES
# /dev/nvme0n1. After first boot the box halts in the initrd — unlock with
# `ssh melina-unlock` and enter the passphrase.
[unix]
[script]
deploy-melina IP USER="root":
    set -euo pipefail
    echo "🚀  Deploying encrypted NixOS to melina 🏡 ..."
    TMP=$(mktemp -d); trap "rm -rf \"$TMP\"" EXIT
    install -d "$TMP/extra/etc/ssh"; install -d -m 700 "$TMP/extra/etc/secrets/initrd"
    ssh-keygen -t ed25519 -N "" -C melina -f "$TMP/extra/etc/ssh/ssh_host_ed25519_key" >/dev/null
    just _stage-unlock melina "$TMP/extra/etc/secrets/initrd"
    echo "🔑  melina host key:"; cat "$TMP/extra/etc/ssh/ssh_host_ed25519_key.pub"
    while :; do
      read -rsp "LUKS passphrase for melina: " PASS; echo
      read -rsp "Confirm passphrase: " PASS2; echo
      if [ -z "$PASS" ]; then echo "  ✗ empty passphrase — try again"; continue; fi
      if [ "$PASS" = "$PASS2" ]; then break; fi
      echo "  ✗ passphrases did not match — try again"
    done
    printf %s "$PASS" > "$TMP/luks.key"; chmod 600 "$TMP/luks.key"
    , nixos-anywhere \
      --generate-hardware-config nixos-generate-config ./modules/hosts/melina/_hardware-configuration.nix \
      --disk-encryption-keys /tmp/luks.key "$TMP/luks.key" \
      --extra-files "$TMP/extra" \
      --flake .#melina --build-on local {{ USER }}@{{ IP }}
    echo "✅  Deployed melina! Unlock on boot: ssh melina-unlock, then restore Home Assistant data + just build-to-melina"

# Encrypted first-install for farum-azula — Oracle Cloud Ampere ARM64 (aarch64),
# fresh Ubuntu. Same flags/flow as deploy-siofra/melina (LUKS root + initrd-SSH
# unlock, independent host and initrd keys). RUN FROM THE MAC (torrent): virby gives it
# a native aarch64-linux builder, so --build-on local builds the closure without
# QEMU and copies only the finished system to the installer (no flake eval there,
# which is what tripped --build-on remote on an input `-source`). The printed host
# key is NEW — replace the farum-azula entry in keys.nix with it, rekey, push, then
# `just build-to-farum-azula`.
[unix]
[script]
deploy-farum-azula IP USER="ubuntu":
    set -euo pipefail
    echo "🚀  Deploying encrypted NixOS to farum-azula (Oracle ARM64) 🌩️ ..."
    TMP=$(mktemp -d); trap "rm -rf \"$TMP\"" EXIT
    install -d "$TMP/extra/etc/ssh"; install -d -m 700 "$TMP/extra/etc/secrets/initrd"
    ssh-keygen -t ed25519 -N "" -C farum-azula -f "$TMP/extra/etc/ssh/ssh_host_ed25519_key" >/dev/null
    just _stage-unlock farum-azula "$TMP/extra/etc/secrets/initrd"
    echo "🔑  farum-azula host key (REPLACE the farum-azula entry in keys.nix, then rekey):"; cat "$TMP/extra/etc/ssh/ssh_host_ed25519_key.pub"
    while :; do
      read -rsp "LUKS passphrase for farum-azula: " PASS; echo
      read -rsp "Confirm passphrase: " PASS2; echo
      if [ -z "$PASS" ]; then echo "  ✗ empty passphrase — try again"; continue; fi
      if [ "$PASS" = "$PASS2" ]; then break; fi
      echo "  ✗ passphrases did not match — try again"
    done
    printf %s "$PASS" > "$TMP/luks.key"; chmod 600 "$TMP/luks.key"
    # --build-on local: RUN THIS FROM THE MAC (torrent) — virby gives it a native
    # aarch64-linux builder, so the closure builds natively (no QEMU crash) and only
    # the finished system is copied to the installer. That avoids --build-on remote,
    # where the installer evaluates the flake and chokes fetching an input `-source`
    # unsigned. --no-sync: Oracle Ampere wedges on the pre-kexec sync() (jbd2/sda +
    # kexec block); safe to skip since disko wipes the disk anyway.
    , nixos-anywhere \
      --generate-hardware-config nixos-generate-config ./modules/hosts/farum-azula/_hardware-configuration.nix \
      --disk-encryption-keys /tmp/luks.key "$TMP/luks.key" \
      --extra-files "$TMP/extra" \
      --kexec-extra-flags "--no-sync" \
      --flake .#farum-azula --build-on local {{ USER }}@{{ IP }}
    echo "✅  Deployed farum-azula! Unlock on boot: ssh farum-azula-unlock, then replace the key in keys.nix, rekey, push, just build-to-farum-azula."

# Build and activate nix-darwin on a fresh Mac before installing nh
[macos]
[script]
build-macos-initial:
    set -eo pipefail
    echo "🔨  Building and activating nix-darwin on torrent 🍎 for the first time..."
    sudo nix --extra-experimental-features 'nix-command flakes' run nix-darwin -- switch --flake .#torrent
    echo "✅  Activated nix-darwin on torrent 🍎."

# ── Installer ISO (volcano-manor) ──────────────────────────────────────────────

# Build the offline installer ISO with the full volcano-manor closure baked in
[unix]
[script]
build-volcano-manor-iso:
    set -eo pipefail
    echo "🔨  Building the offline NixOS installer ISO for volcano-manor 🌋..."
    nix build .#nixosConfigurations.volcano-manor-installer.config.system.build.isoImage --log-format internal-json -v 2>&1 | nom --json
    echo "✅  Installer ISO built: $(ls result/iso/*.iso)"

# Write the built ISO to a USB device (defaults to /dev/sdb)
[confirm("This will ERASE the target device. Continue?")]
[unix]
[script]
write-iso device="":
    set -euo pipefail
    ISO=$(ls result/iso/*.iso 2>/dev/null | head -1)
    if [ -z "$ISO" ]; then
      echo "No ISO found. Run 'just build-volcano-manor-iso' first."
      exit 1
    fi
    DEV="{{ device }}"
    if [ -z "$DEV" ]; then
      if lsblk /dev/sdb &>/dev/null; then
        echo "Found /dev/sdb:"
        lsblk /dev/sdb
        DEV="/dev/sdb"
      else
        echo "No device specified and /dev/sdb not found."
        echo "Usage: just write-iso /dev/sdX"
        exit 1
      fi
    fi
    DEV=$(echo "$DEV" | sed 's/[0-9]*$//')
    ISO_SIZE=$(stat --format=%s "$ISO" 2>/dev/null || stat -f%z "$ISO")
    ISO_SIZE_MB=$(( ISO_SIZE / 1024 / 1024 ))
    echo "Writing $ISO (${ISO_SIZE_MB}MB) -> $DEV"
    for part in $(lsblk -ln -o NAME "$DEV" | tail -n +2); do
      if mountpoint -q "/dev/$part" 2>/dev/null || findmnt "/dev/$part" &>/dev/null; then
        echo "Unmounting /dev/$part..."
        sudo umount "/dev/$part" || true
      fi
    done
    START=$(date +%s)
    if command -v pv &>/dev/null; then
      pv -petab -s "$ISO_SIZE" < "$ISO" | sudo dd of="$DEV" bs=4M oflag=sync 2>/dev/null
    else
      sudo dd if="$ISO" of="$DEV" bs=4M status=progress oflag=sync
    fi
    ELAPSED=$(( $(date +%s) - START ))
    MINS=$(( ELAPSED / 60 ))
    SECS=$(( ELAPSED % 60 ))
    echo "✅  ISO written to $DEV in ${MINS}m${SECS}s"

# ── Raspberry Pi SD image (scarab) ────────────────────────────────────────

# Cross-builds aarch64 via binfmt on x86_64; builds natively on aarch64.
# --accept-flake-config trusts the nixos-raspberrypi cachix substituter.
# --fallback builds from source when a substituter serves a corrupt/partial NAR
# (e.g. the attic cache occasionally truncates firmware/zfs-user NARs).
# Build the scarab SD-card image (uncompressed .img)
[unix]
[script]
build-scarab-image:
    set -eo pipefail
    echo "🔨  Building the aarch64 NixOS SD card image for scarab 🕷️ (compiling the Pi kernel if needed)..."
    nix build .#nixosConfigurations.scarab.config.system.build.sdImage --accept-flake-config --fallback --log-format internal-json -v 2>&1 | nom --json
    echo "✅  SD card image built: $(ls result/sd-image/*.img)"

# Bake the SSH host key into the built image's ext4 root and emit a standalone,
# ready-to-flash .img — no block device is touched. Pure userspace (debugfs), so
# it needs no root, no loopback, and no mount: runs on macOS and Linux alike
# (macOS can't mount ext4, but debugfs writes it directly).
# The host key is pulled from 1Password (item "Crawler RasPi Nixos SSH Key" in
# vault "Private", fields "private key"/"public key"), the same way secret-helper
# sources keys via `op read`. The injected /etc/ssh/ssh_host_ed25519_key is the
# agenix identity that decrypts wifi/attic on first boot.
# Pass img= to bake an image built elsewhere; otherwise it auto-detects
# ./result/sd-image/*.img. Pass key=/path/to/privkey to read from disk instead
# of 1Password.
# Usage: just bake-scarab-image [out.img] [img=/path/to/raw.img] [item=] [vault=] [key=]
[unix]
[script]
bake-scarab-image out="scarab-sd.img" img="" item="Crawler RasPi Nixos SSH Key" vault="Private" key="":
    set -euo pipefail
    IMG="{{ img }}"
    if [ -z "$IMG" ]; then
      IMG=$(ls result/sd-image/*.img 2>/dev/null | head -1)
    fi
    if [ -z "$IMG" ] || [ ! -f "$IMG" ]; then
      echo "No image found. Pass img=/path/to/raw.img, or run 'just build-scarab-image' first."
      exit 1
    fi
    OUT="{{ out }}"

    # Resolve the host key into private/public temp files (mode 600, removed on
    # exit). Default source is 1Password; key= overrides with an on-disk privkey.
    PRIV=$(mktemp); PUB=$(mktemp)
    chmod 600 "$PRIV" "$PUB"
    trap 'rm -f "$PRIV" "$PUB"' EXIT
    KEY="{{ key }}"
    if [ -n "$KEY" ]; then
      [ -f "$KEY" ] || { echo "Key file '$KEY' not found"; exit 1; }
      cp "$KEY" "$PRIV"
      if [ -f "$KEY.pub" ]; then cp "$KEY.pub" "$PUB"; else ssh-keygen -y -f "$PRIV" > "$PUB"; fi
      echo "Using on-disk host key: $KEY"
    else
      command -v op >/dev/null 2>&1 || { echo "1Password CLI 'op' not found (needed to fetch the host key)"; exit 1; }
      echo "Fetching host key from 1Password: {{ item }} (vault {{ vault }})"
      op read "op://{{ vault }}/{{ item }}/private key?ssh-format=openssh" > "$PRIV"
      op read "op://{{ vault }}/{{ item }}/public key" > "$PUB"
      [ -s "$PRIV" ] && [ -s "$PUB" ] || { echo "Failed to read host key from 1Password"; exit 1; }
    fi

    # Copy the store image (0444) to a writable, user-owned file. Prefer a
    # copy-on-write clone (instant on APFS/btrfs); fall back to a full copy.
    echo "Copying image -> $OUT"
    if   cp --reflink=auto "$IMG" "$OUT" 2>/dev/null; then :
    elif cp -c             "$IMG" "$OUT" 2>/dev/null; then :
    else cp                "$IMG" "$OUT"; fi
    chmod u+w "$OUT"

    # Find the ext4 root partition (MBR type 0x83) and its byte offset. The MBR
    # partition table lives at byte 446; each 16-byte entry holds the type at
    # +4 and the little-endian start LBA at +8.
    OFF=""
    for slot in 0 1 2 3; do
      base=$((446 + slot * 16))
      ptype=$(dd if="$OUT" bs=1 skip=$((base + 4)) count=1 2>/dev/null | od -An -tu1 | tr -d ' ')
      if [ "$ptype" = "131" ]; then   # 0x83 = Linux
        start=$(dd if="$OUT" bs=1 skip=$((base + 8)) count=4 2>/dev/null | od -An -tu4 | tr -d ' ')
        OFF=$((start * 512))
        break
      fi
    done
    if [ -z "$OFF" ]; then
      echo "No Linux (ext4, type 0x83) partition found in $OUT"
      exit 1
    fi
    echo "ext4 root partition at byte offset $OFF — injecting host key via debugfs"

    # debugfs from e2fsprogs; use it from PATH if present, else from nixpkgs.
    # DEBUGFS_PAGER=cat stops debugfs piping output through a pager (no q prompt).
    export DEBUGFS_PAGER=cat
    DEBUGFS=(debugfs)
    command -v debugfs >/dev/null 2>&1 || DEBUGFS=(nix shell nixpkgs#e2fsprogs -c debugfs)

    # Inject the key into the ext4 root entirely in userspace at the partition
    # offset. NixOS generates most of /etc at boot but preserves pre-seeded
    # ssh_host_*_key files, so creating /etc/ssh here is enough.
    DBG=$(mktemp)
    cat > "$DBG" <<EOF
    mkdir /etc
    sif /etc mode 040755
    mkdir /etc/ssh
    sif /etc/ssh mode 040755
    cd /etc/ssh
    rm ssh_host_ed25519_key
    rm ssh_host_ed25519_key.pub
    write $PRIV ssh_host_ed25519_key
    write $PUB ssh_host_ed25519_key.pub
    sif ssh_host_ed25519_key mode 0100600
    sif ssh_host_ed25519_key uid 0
    sif ssh_host_ed25519_key gid 0
    sif ssh_host_ed25519_key.pub mode 0100644
    sif ssh_host_ed25519_key.pub uid 0
    sif ssh_host_ed25519_key.pub gid 0
    EOF
    # Run the injection quietly; keep the log only to show it if something fails.
    LOG=$(mktemp)
    "${DEBUGFS[@]}" -w -f "$DBG" "$OUT?offset=$OFF" >"$LOG" 2>&1 || true
    rm -f "$DBG"

    # Confirm by reading the pubkey back out of the image and matching the source.
    want=$(awk '{print $2}' "$PUB")
    got=$("${DEBUGFS[@]}" -R "cat /etc/ssh/ssh_host_ed25519_key.pub" "$OUT?offset=$OFF" 2>/dev/null | awk '{print $2}')
    if [ -z "$want" ] || [ "$want" != "$got" ]; then
      echo "❌  Host key injection failed. debugfs output:"
      cat "$LOG"; rm -f "$LOG"
      exit 1
    fi
    rm -f "$LOG"

    SIZE=$(du -h "$OUT" | cut -f1)
    echo "✅  Ready: $OUT (${SIZE}) — host key injected & verified."
    echo "   Copy it to your Mac and write to the SD card, e.g.:"
    echo "     • Raspberry Pi Imager / Balena Etcher → choose 'Use custom' → $OUT"
    echo "     • or on macOS:  diskutil list   →   diskutil unmountDisk /dev/diskN"
    echo "                     sudo dd if=$OUT of=/dev/rdiskN bs=4M status=progress   (rdiskN = raw, faster)"

# ── Secrets & packages ─────────────────────────────────────────────────────

# Manage agenix secrets (add/edit/remove/decrypt/rekey/list)
[unix]
secret *args:
    @secret-helper {{ args }}

# ── Repo checks & maintenance ──────────────────────────────────────────────

nix_system := arch() + "-" + if os() == "macos" { "darwin" } else { os() }

# Validate flake outputs, then evaluate/build this system's checks in parallel.
# Keep flake check's validation gate: nix-fast-build alone is not equivalent.
[unix]
[script]
check: lint
    set -euo pipefail
    export NIXPKGS_ALLOW_UNSUPPORTED_SYSTEM=1 NIXPKGS_ALLOW_UNFREE=1 NIXPKGS_ALLOW_BROKEN=1
    echo "🔍  Checking Nix config for {{ nix_system }}..."
    nix --extra-experimental-features 'nix-command flakes' flake check --no-build --impure --system {{ nix_system }} --show-trace --option abort-on-warn true
    nix-fast-build --flake '.#checks.{{ nix_system }}' --impure --eval-workers 2 --max-jobs 2
    echo "✅  Check completed!"

# Build an attribute set without activation (e.g. just fast-build packages).
# Limit evaluation concurrency: each worker can use several GiB of RAM.

# Build a flake output group in parallel without activating it
[unix]
[script]
fast-build target="checks" *args="":
    set -eo pipefail
    echo '🔨  Building {{ target }} for {{ nix_system }} in parallel (no activation)...'
    nix-fast-build --flake '.#{{ target }}.{{ nix_system }}' --eval-workers 2 --max-jobs 2 {{ args }}

# Format all nix files (nixfmt)
[unix]
[script]
lint:
    set -eo pipefail
    echo "📝  Linting Nix config..."
    nix --extra-experimental-features 'nix-command flakes' fmt
    echo "✅  Nix config linted!"

# pi is not a flake input, so `flake-update` cannot reach it. pi-nix builds pi
# from the GitHub source tarball, because its tooling needs the source tree:
# regenerate-models reads it, the extension checks typecheck against pi's
# published .d.ts, and bun.nix threads a workspaceRoot through the workspace
# packages. The version therefore lives in pi-nix's VERSION.json, and
# `sync-upstream` finds the newest tag itself, prefetches it, and regenerates
# bun.nix, the npm lockfile and all three hashes.
#
# Deliberately does not commit or push. The result changes what pi IS, and the
# chain after it is pi-nix -> agent-skills -> here, each with its own lock bump.
#
# Not idempotent, and that is the trap. `bun install` re-resolves the dependency
# tree against npm as it is today, so a run on an unchanged pi still rewrites
# bun.lock and bun.nix with newer transitive pins. If the tag did not move,
# check `git -C ../Development/pi-nix diff --stat` and revert unless the
# dependency bump is one you actually want and are willing to rebuild behind.
#
# Bump pi to the newest upstream tag (pi is not a flake input).
[unix]
[script]
update-pi:
    set -euo pipefail
    pinix="{{ justfile_directory() }}/../Development/pi-nix"
    [[ -d "$pinix" ]] || { echo "❌  pi-nix not found at $pinix"; exit 1; }
    echo "🔄  Syncing pi-nix to the newest upstream pi tag..."
    before=$(jq -r .rev "$pinix/VERSION.json")
    # pi's build rejects model data generated for an older release.
    (cd "$pinix" && nix run .#sync && nix run .#regenerate-models)
    after=$(jq -r .rev "$pinix/VERSION.json")
    if [[ "$before" == "$after" ]]; then
      echo "✅  Already on $after"
    else
      echo "✅  $before -> $after"
      echo '    Next: commit and push pi-nix, bump its lock in agent-skills,'
      echo '    then: just flake-update'
    fi

# Update every flake input. NOTE: pi is not one of them — see `just update-pi`.
[unix]
[script]
flake-update:
    set -euo pipefail
    nixflags=(--extra-experimental-features 'nix-command flakes')
    echo "🔄  Updating flake..."
    {{ with_github_auth }} nix "${nixflags[@]}" flake update
    just update-flake-hashes
    echo "✅  Flake updated!"

# Refresh local Cargo vendor pins for Punktfunk and Gram.
[unix]
[script]
update-flake-hashes:
    set -eo pipefail
    {{ with_github_auth }} python3 modules/nix/_update-flake-hashes.py

# Discover local release packages; selectors restrict the update to particular outputs.
[unix]
[positional-arguments]
[script]
update-pkgs *names:
    set -euo pipefail
    python3 modules/nix/_update-packages.py nix "$@"

# Inspect the Linux update plan without fetching releases or installing anything.
[linux]
[script]
update-plan:
    set -eo pipefail
    python3 modules/nix/_update-packages.py plan

# Update the current Linux user's independently installed tools, not system services.
[linux]
[script]
update-user-tools:
    set -eo pipefail
    python3 modules/nix/_update-packages.py user

# Audit a built Nix closure. Fail on High/Critical findings or a scanner error.
[unix]
[positional-arguments]
[script]
audit-closure closure:
    set -euo pipefail
    scratch=$(mktemp -d)
    trap 'rm -rf -- "$scratch"' EXIT
    nix --extra-experimental-features 'nix-command flakes' shell --inputs-from . nixpkgs#sbomnix nixpkgs#grype --command bash -euc '
      sbomnix --require-cpe-dictionary --cdx="$2/closure.cdx.json" --csv= --spdx= "$1"
      status=0
      GRYPE_DB_AUTO_UPDATE=true GRYPE_DB_REQUIRE_UPDATE_CHECK=true GRYPE_DB_VALIDATE_AGE=true \
        grype "sbom:$2/closure.cdx.json" --fail-on high -o table -o "json=$2/grype.json" || status=$?
      if [[ "$status" == 2 ]]; then
        # Keep the original table visible. Only a verified exception can clear a threshold failure.
        python3 modules/nix/_review-closure-findings.py "$2/grype.json"
      else
        exit "$status"
      fi
    ' audit-closure "$1" "$scratch"

[private]
[unix]
[script]
_update-build-audit:
    set -euo pipefail
    scratch=$(mktemp -d)
    trap 'rm -rf -- "$scratch"' EXIT
    just build --out-link "$scratch/system"
    closure=$(readlink "$scratch/system")
    just audit-closure "$closure"

# Build and audit before touching user-managed installations. Does not switch NixOS.
[linux]
update-all: flake-update update-pkgs _update-build-audit update-user-tools
    @echo "Update sweep complete. Review the diff before switching."

[macos]
update-all: flake-update update-pkgs _update-build-audit
    @echo "Update sweep built and audited. Review the diff before switching."

# Garbage-collect old generations and store paths.
# nh clean can't delete the root-owned system profile without elevation and
# silently skips it (leaving old generations pinned), so prune system
# generations explicitly with sudo first, then let nh clean the user profiles
# + gcroots, then sweep every now-unreferenced path from the store.
[unix]
[script]
nix-gc:
    set -eo pipefail
    echo "🧹  Pruning root-owned system generations (needs sudo, keeps last 5)…"
    sudo nix-env -p /nix/var/nix/profiles/system --delete-generations +5
    echo "🧹  Cleaning user profiles + gcroots…"
    nh clean all --keep-since 7d --keep 3
    echo "🧹  Sweeping unreferenced store paths…"
    nix store gc
    echo "✅  Garbage collected!"

# Preview fast GC without changing profile retention. This newer collector
# writes Nix's DB directly; keep nix-gc above as the conservative default.
# --dry-run can still clean stale auto-root links and take the GC lock.
# To collect after reviewing: just nix-gc-fast collect
[unix]
[script]
nix-gc-fast mode="preview":
    set -euo pipefail
    case "{{ mode }}" in
      preview) sudo fast-nix-gc --dry-run --no-vacuum ;;
      collect) sudo fast-nix-gc --no-vacuum ;;
      *) echo "Usage: just nix-gc-fast [preview|collect]" >&2; exit 1 ;;
    esac

# Register the projects declared in the Hydra project registry.
[script]
hydra-projects user="joe":
    set -euo pipefail
    url=$(just _secret-domain hydraUrl)
    user={{ quote(user) }}
    args=(modules/hosts/erdtree/_hydra/apply-projects.py .hydra/projects.json "$url" "$user")
    if [[ "$user" == joe && -f "${DOTFILES_SECRETS:-$HOME/dotfiles-secrets}/hydra-admin-password.age" ]]; then
      # secret-helper prints a confirmation on stdout; send only decrypted bytes to Python.
      secret-helper decrypt hydra-admin-password /dev/fd/3 3>&1 >/dev/null |
        python3 "${args[@]}" --password-stdin
    else
      python3 "${args[@]}"
    fi

# ── Private helpers ────────────────────────────────────────────────────────

# Copy only this unlock identity; never seed the initrd with the stage-2 SSH key.
[private]
_stage-unlock host dest:
    #!/usr/bin/env bash
    set -euo pipefail
    src=${UNLOCK_SECRETS_DIR:?Set UNLOCK_SECRETS_DIR to the enrolled initrd secrets directory}
    node={{ quote(host) }}-unlock
    dest={{ quote(dest) }}
    test -s "$src/$node.state" && test -s "$src/${node}_ed25519_key" || { echo "Missing $node enrollment files" >&2; exit 1; }
    install -m 600 "$src/$node.state" "$dest/$node.state"
    install -m 600 "$src/${node}_ed25519_key" "$dest/${node}_ed25519_key"

# Read a value from the dotfiles-secrets input's domains.nix
[private]
_secret-domain key:
    #!/usr/bin/env bash
    set -euo pipefail
    export DOTFILES_DOMAIN_KEY={{ quote(key) }}
    # Resolve the pinned input without opening the checkout through libgit2.
    nix_github_auth_required=1 {{ with_github_auth }} nix eval --raw --impure --expr '
      let
        lock = builtins.fromJSON (builtins.readFile ./flake.lock);
        node = lock.nodes.${lock.nodes.${lock.root}.inputs.dotfiles-secrets}.locked;
        secrets = builtins.fetchTree { inherit (node) type owner repo rev narHash; };
      in (import "${secrets.outPath}/domains.nix").${builtins.getEnv "DOTFILES_DOMAIN_KEY"}'

# Per-machine build durations, kept local (gitignored). Predictions are
# per-host and read straight from this file; nothing to sync anywhere.
build_times_file := ".build-times"

[private]
_show-build-prediction host:
    #!/usr/bin/env bash
    file="{{ build_times_file }}"
    if [[ ! -f "$file" ]]; then exit 0; fi
    times=$(grep "^{{ host }}:" "$file" 2>/dev/null | cut -d: -f2)
    if [[ -z "$times" ]]; then exit 0; fi
    last=$(echo "$times" | tail -1)
    avg=$(echo "$times" | awk '{s+=$1; n++} END {printf "%.0f", s/n}')
    fmt_time() {
      local s=$1
      if (( s >= 60 )); then
        printf "%dm%02ds" $((s/60)) $((s%60))
      else
        printf "%ds" "$s"
      fi
    }
    echo "⏱ est. $(fmt_time $last) (∅ $(fmt_time $avg))"

[private]
_record-build-time host seconds:
    #!/usr/bin/env bash
    set -euo pipefail
    file="{{ build_times_file }}"
    mkdir -p "$(dirname "$file")"
    touch "$file"
    # Keep last 5 entries per host. grep+tail returns 1 when there's no
    # prior entry (first build for this host), so swallow the exit code.
    existing=$(grep "^{{ host }}:" "$file" 2>/dev/null | tail -4 || true)
    grep -v "^{{ host }}:" "$file" > "$file.tmp" 2>/dev/null || true
    if [[ -n "$existing" ]]; then
      echo "$existing" >> "$file.tmp"
    fi
    echo "{{ host }}:{{ seconds }}" >> "$file.tmp"
    mv "$file.tmp" "$file"

[private]
_finish-build host start_time exit_code:
    #!/usr/bin/env bash
    elapsed=$(( $(date +%s) - {{ start_time }} ))
    if (( elapsed >= 60 )); then
      fmt=$(printf "%dm%02ds" $((elapsed/60)) $((elapsed%60)))
    else
      fmt="${elapsed}s"
    fi
    if [[ {{ exit_code }} -eq 0 ]]; then
      just _record-build-time "{{ host }}" "$elapsed"
      echo "✅  Built! ⏱️  ${fmt}"
    else
      echo "❌  Build failed after ⏱️  ${fmt}"
      exit {{ exit_code }}
    fi

stale_days := "7"

[private]
_check-maintenance:
    #!/usr/bin/env bash
    stale_seconds=$(( {{ stale_days }} * 86400 ))
    now=$(date +%s)
    # Freshness comes from the artifact itself: flake-update keeps flake.lock
    # fresh (newest input's lastModified).
    check_task() {
      local label=$1 cmd=$2 last_ts=$3
      if [[ -z "$last_ts" ]]; then
        echo -e "\033[0;33m[WARN]\033[0m $label has never been run; consider: just $cmd"
      elif (( now - last_ts > stale_seconds )); then
        echo -e "\033[0;33m[WARN]\033[0m $label last refreshed $(( (now - last_ts) / 86400 ))d ago; consider: just $cmd"
      fi
    }
    pins_ts=$(jq -r '[.nodes[].locked.lastModified // empty] | max // empty' flake.lock 2>/dev/null || true)
    check_task "Flake inputs" "flake-update" "$pins_ts"
