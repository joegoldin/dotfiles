#!/usr/bin/env bash
# just names the temporary script after the recipe. Never send arbitrary
# command arguments, environment values or build output to the terminal.
if [[ ! -t 2 || ${TERM:-} == dumb ]]; then
  exec bash "$@"
fi

recipe=${1##*/}
case "$recipe:$2" in
  _nh-os:build|_nh-os:switch|_nh-os:boot|_nh-darwin:build|_nh-darwin:switch) recipe=$2 ;;
  _update-build-audit:*) recipe=update-build-audit ;;
esac

# OSC 7501: omit progress when nh has no measured percentage. Keep its TTY
# intact so interactive prompts and native progress output still work.
report() {
  local label
  label=$(printf 'just %s' "$2" | base64 | tr -d '\r\n') || return 0
  printf '\033]7501;state=%s:app=just:title=%s:msg=%s\033\134' "$1" "$label" "$label" >&2 || :
}

finish() {
  if [[ -n ${DOTFILES_JUST_PARENT:-} ]]; then
    report working "$DOTFILES_JUST_PARENT"
  else
    case $1 in
      0) report 'done' "$recipe" ;;
      129|130|143) report idle "$recipe" ;;
      *) report error "$recipe" ;;
    esac
  fi
}

trap 'finish "$?"' EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM
report working "$recipe"
DOTFILES_JUST_PARENT=$recipe bash "$@"
