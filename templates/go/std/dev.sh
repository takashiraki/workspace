#!/bin/sh
# 1秒ごとにファイルの変更を確認し、変わっていたら go run をやり直す
# (macOS の Docker では変更の通知が届かないことがあるため、通知に頼らない)
snapshot() {
  find . -path ./.git -prune -o -type f \
    \( -name '*.go' -o -name go.mod -o -name go.sum -o -name .env -o -name '*.html' -o -name '*.tmpl' \) \
    -exec stat -c '%n %Y %s' {} + 2>/dev/null | sort | cksum
}
stop() { [ -z "$pid" ] || { kill -- "-$pid" 2>/dev/null; wait "$pid" 2>/dev/null; }; }
trap 'stop; exit 0' TERM INT
pid=
while true; do
  before=$(snapshot)
  stop
  setsid go run . &
  pid=$!
  while [ "$(snapshot)" = "$before" ]; do sleep 1; done
  echo '[dev] changed, restarting'
done
