### DISCLAIMER: This is a third party addition to dockcheck - best effort testing.
NOTIFY_WXPUSHER_VERSION="v0.1"

trigger_wxpusher_notification() {
  local channel="${1:-wxpusher}" token_var payload trace=false
  if [[ $- == *x* ]]; then
    set +x
    trace=true
  fi

  token_var=$(printf '%s_SPT' "$channel" | LC_ALL=C tr '[:lower:]' '[:upper:]')
  if [[ ! $token_var =~ ^[A-Z_][A-Z0-9_]*$ ]]; then
    printf '\nInvalid WxPusher channel name.\n'
    NotifyError=true
  elif [[ ${!token_var:-} != SPT_?* || ${!token_var:-} == *[!A-Za-z0-9_-]* ]]; then
    printf '\nWxPusher requires one Simple Push Token in %s.\n' "$token_var"
    NotifyError=true
  # Pass the token and message through stdin, keeping them out of process arguments.
  elif ! payload=$(printf '%s\0%s\0%s' "${!token_var}" "$MessageTitle" "$MessageBody" |
      "$jqbin" -Rsc 'split("\u0000") | {spt: .[0], summary: .[1][:100], content: .[2], contentType: 1}' 2>/dev/null); then
    printf '\nFailed to encode the WxPusher notification.\n'
    NotifyError=true
  # Append the HTTP status as a second JSON value. Check acceptance for the single recipient.
  elif ! printf '%s' "$payload" |
      curl -q --silent --fail --connect-timeout "${CurlConnectTimeout:-5}" --max-time 20 \
        --header 'Content-Type: application/json' --data-binary @- --write-out '\n%{http_code}' \
        'https://wxpusher.zjiecode.com/api/send/message/simple-push' |
      "$jqbin" -es 'length == 2 and (.[1] >= 200 and .[1] < 300) and
        (.[0] | .code == 1000 and (.data | type == "array" and length == 1 and .[0].code == 1000))' >/dev/null 2>&1; then
    printf '\nWxPusher notification failed or acceptance could not be verified.\n'
    NotifyError=true
  fi

  # A nonzero return would tell the dispatcher that this function is missing.
  if [[ "$trace" == true ]]; then set -x; fi
  return 0
}
