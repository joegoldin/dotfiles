#!/usr/bin/env bash
set -euo pipefail

script=$(dirname "$0")/_motu-capture-recover.sh
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export PCM_STATUS="$tmp/status" PATH="$tmp:$PATH"

cat >"$tmp/systemctl" <<'EOF'
#!/usr/bin/env bash
echo 3949980
EOF
cat >"$tmp/sleep" <<'EOF'
#!/usr/bin/env bash
if [[ $scenario == transient ]]; then echo 'state: RUNNING' >"$PCM_STATUS"; fi
EOF
cat >"$tmp/pw-cli" <<'EOF'
#!/usr/bin/env bash
set -eu
echo "$*" >>"$PCM_STATUS.calls"
if [[ $1 == info ]]; then
  echo 'state: "running"'
  if [[ $scenario != playback ]]; then echo 'factory.name = "api.alsa.pcm.source"'; fi
elif [[ $scenario == recover ]]; then
  echo 'state: RUNNING' >"$PCM_STATUS"
fi
EOF
chmod +x "$tmp"/{sleep,systemctl,pw-cli}

export scenario
for scenario in absent closed healthy transient foreign playback recover stuck; do
  echo "Testing $scenario"
  : >"$PCM_STATUS.calls"
  case $scenario in
    absent) ;;
    closed) echo closed >"$PCM_STATUS" ;;
    healthy) echo 'state: RUNNING' >"$PCM_STATUS" ;;
    foreign) printf 'state: XRUN\nowner_pid   : 1\n' >"$PCM_STATUS" ;;
    *) printf 'state: XRUN\nowner_pid   : 3949980\n' >"$PCM_STATUS" ;;
  esac
  result=0
  bash "$script" || result=$?
  if [[ $scenario == stuck ]]; then [[ $result == 1 ]]; else [[ $result == 0 ]]; fi
  case $scenario in
    recover|stuck) diff -u - "$PCM_STATUS.calls" <<'EOF'
info alsa_input.hw_M2_0
send-command alsa_input.hw_M2_0 Suspend {}
EOF
      ;;
    playback) [[ $(cat "$PCM_STATUS.calls") == 'info alsa_input.hw_M2_0' ]] ;;
    *) [[ ! -s $PCM_STATUS.calls ]] ;;
  esac
done
