#!/usr/bin/env bash
set -euo pipefail

# On resume ALSA can stay in XRUN while PipeWire's real-time capture loop
# keeps scheduling the entire mic graph as if the device were running.
status=${PCM_STATUS:-/proc/asound/M2/pcm0c/sub0/status}
node=alsa_input.hw_M2_0

xrun() {
  [[ -r "$status" ]] && grep -q '^state: XRUN$' "$status"
}

xrun || exit 0
sleep 2
xrun || exit 0

# Don't wake PipeWire or disturb another program using the hardware directly.
pid=$(systemctl --user show pipewire.service -p MainPID --value)
[[ $pid != 0 ]] && grep -Eq "^owner_pid +: $pid$" "$status" || exit 0
info=$(pw-cli info "$node")
[[ $info == *'state: "running"'* && $info == *'factory.name = "api.alsa.pcm.source"'* ]] || exit 0
xrun || exit 0

# Suspend closes the PCM. Existing links reopen it automatically, without
# restarting playback, PulseMeeter, or clients. Never force an idle mic on.
echo "MOTU M2 capture stuck in XRUN; suspending $node"
pw-cli send-command "$node" Suspend '{}'
sleep 2
if xrun; then
  echo 'MOTU M2 capture still in XRUN after suspend' >&2
  exit 1
fi
