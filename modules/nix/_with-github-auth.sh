#!/usr/bin/env bash
# Nix and nh can log command arguments or environment overrides. Pass only a
# private config file's path, never the token, across the process boundary.
set +x
set -euo pipefail

if [[ -n ${nix_github_auth_config:-} ]]; then
  export NIX_CONFIG="${NIX_CONFIG:+$NIX_CONFIG$'\n'}$nix_github_auth_config"
fi

if ! token=$(gh auth token --hostname github.com 2>/dev/null) || [[ -z $token ]]; then
  if [[ ${nix_github_auth_required:-0} == 1 ]]; then
    echo 'GitHub authentication required; run gh auth login for github.com.' >&2
    exit 1
  fi
  exec "$@"
fi

# Reject config syntax or extra lines without echoing unexpected output.
if [[ ! $token =~ ^[a-zA-Z0-9_-]+$ ]]; then
  echo 'Unexpected GitHub token format from gh auth token.' >&2
  exit 1
fi

config=$(mktemp /tmp/dotfiles-nix-github.XXXXXXXX)
trap 'rm -f -- "$config"' EXIT
printf 'access-tokens = github.com=%s\n' "$token" > "$config"
unset token
# If a remote invocation inherits NIX_CONFIG, this local path won't exist there.
export NIX_CONFIG="${NIX_CONFIG:+$NIX_CONFIG$'\n'}!include $config"
"$@"
