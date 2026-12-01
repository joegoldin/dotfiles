read_github_token() {
  local pattern line
  pattern='^[[:space:]]*access-tokens[[:space:]]*=[[:space:]]*github\.com=([a-zA-Z0-9_]+)[[:space:]]*$'
  [[ -r $1 ]] || return 1
  while IFS= read -r line || [[ -n $line ]]; do
    if [[ $line =~ $pattern ]]; then
      printf '%s\n' "${BASH_REMATCH[1]}"
      return 0
    fi
  done < "$1"
  return 1
}
