#!/usr/bin/env bash
# Sourced by the nh recipes. Keep --build-on separate from the activation target.
builder_address() {
  local address=$1 user=${2:-}
  if [[ ! $address =~ ^([a-zA-Z0-9_][a-zA-Z0-9_.-]*@)?[a-zA-Z0-9_][a-zA-Z0-9_.-]*$ ]]; then
    echo 'Expected --build-on HOST or --build-on USER@HOST' >&2
    return 2
  fi
  if [[ $address == *@* ]]; then
    echo "$address"
  else
    if [[ -z $user ]]; then user=$(just _secret-domain sshUser) || return; fi
    echo "$user@$address"
  fi
}

# Local recipes accept arbitrary nh arguments. Don't interpret nix arguments
# after the separator or register just flags that would reject unknown options.
local_nh_args() {
  NH_ARGS=()
  local builder arg
  while (( $# )); do
    arg=$1
    shift
    case $arg in
      --) NH_ARGS+=(-- "$@"); break ;;
      --build-on|--build-on=*)
        if [[ $arg == --build-on ]]; then
          arg=${1:-}
          if (( $# )); then shift; fi
        else
          arg=${arg#*=}
        fi
        builder=$(builder_address "$arg") || return
        NH_ARGS+=(--build-host "$builder") ;;
      *) NH_ARGS+=("$arg") ;;
    esac
  done
}

build_cloud() {
  set -euo pipefail
  local machine=$1 requested=$2 use_local=$3 user target
  user=$(just _secret-domain sshUser)
  target="$user@$machine"
  set --
  if [[ $machine == rennala ]]; then
    target="$user@$(just _secret-domain rennalaSshDomain)"
    set -- --fallback
  fi
  build_to "$machine" "$requested" "$use_local" "$target" "$target" "$@"
}

build_to() {
  set -euo pipefail
  local machine=$1 requested=$2 use_local=$3 target=$4 default_builder=$5
  shift 5
  if [[ $use_local == yes && -n $requested ]]; then
    echo 'Choose either --local or --build-on, not both.' >&2
    return 2
  fi
  local action=switch elevation=passwordless
  if [[ $machine == malenia ]]; then
    if [[ ${boot_only:-no} == yes ]]; then action=boot; fi
    elevation=$(command -v sudo)
  fi
  local builder=$default_builder description=locally
  local -a args=(--target-host "$target")
  if [[ $use_local == yes ]]; then
    builder=
  elif [[ -n $requested ]]; then
    builder=$(builder_address "$requested" "${target%@*}")
  fi
  if [[ -n $builder ]]; then
    args+=(--build-host "$builder")
    description="on ${builder#*@}"
  fi
  echo "🔨  Building NixOS $description for $machine (nh os $action)..."
  bash modules/nix/_with-github-auth.sh nh os "$action" . -H "$machine" "${args[@]}" \
    --elevation-strategy "$elevation" --accept-flake-config "$@"
  if [[ $action == boot ]]; then
    echo "✅  $machine will use the new NixOS configuration on next boot."
  else
    echo "✅  Switched $machine to the new NixOS configuration."
  fi
}
