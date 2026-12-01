# Git invokes helpers for both reads and writes; only answer GitHub HTTPS lookups.
[[ $1 == get ]] || exit 0
protocol= host=
while IFS='=' read -r key value && [[ -n $key ]]; do
  case $key in
    protocol) protocol=$value ;;
    host) host=$value ;;
  esac
done
[[ $protocol == https && $host == github.com ]] || exit 0
if token=$(read_github_token "${NIX_USER_CONF_FILES:-}"); then
  printf 'username=x-access-token\npassword=%s\n' "$token"
fi
