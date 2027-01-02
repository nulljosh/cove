#!/bin/bash
# Screenshots of the iPhone app against a local Cove with made-up people: apple/shots.sh <Cove.app> <out folder>
set -euo pipefail
cd "$(dirname "$0")/.."
APP=$(cd "$1" && pwd); mkdir -p "$2"; OUT=$(cd "$2" && pwd)
URL=http://127.0.0.1:8788
COVE_DB=$(mktemp -u).db node dev.mjs & SERVER=$!
trap 'kill $SERVER' EXIT
for n in $(seq 50); do curl -fs "$URL" > /dev/null && break; sleep 0.2; done

as() { curl -fsS -X "$2" "$URL/api$3" -H "authorization: Bearer dev:u-$1" -H 'content-type: application/json' ${4:+-d "$4"} > /dev/null; }
as ana PUT /me '{"handle":"ana","name":"Ana Reyes"}'
as ben PUT /me '{"handle":"ben","name":"Ben Okafor"}'
as cy PUT /me '{"handle":"cyrus","name":"Cy Tran"}'
as ana POST /friends/ben; as ben POST /friends/ana; as cy POST /friends/ana
as ben POST /posts '{"body":"Tide is out. Walking the flats at six if anyone wants to come."}'
as ana POST /posts '{"body":"Made too much soup again. Bring a jar."}'
as ben POST /messages/ana '{"body":"Saving a jar for you."}'

as ben POST /events "{\"title\":\"Soup night\",\"place\":\"Ben's porch\",\"note\":\"Bring a jar.\",\"at\":$(( ($(date +%s) + 172800) * 1000 )),\"guests\":[\"ana\"]}"
as ben POST /posts/2/like
as ben POST /posts/2/replies '{"body":"I have two jars."}'
as ben POST /groups '{"name":"Flats walkers"}'
as ben POST /groups/1/members/ana; as ana POST /groups/1/join
as ben POST /posts '{"body":"Boots by the door. Meet at the red shed.","group":1}'

DEVICE=$(xcrun simctl list devices available -j | python3 -c 'import json,sys
d=json.load(sys.stdin)["devices"]
print([x["udid"] for k in sorted(d) if "iOS-26" in k for x in d[k] if x["name"].startswith("iPhone")][-1])')
xcrun simctl boot "$DEVICE"; xcrun simctl bootstatus "$DEVICE" > /dev/null
xcrun simctl install "$DEVICE" "$APP"
shot() { # name, tab, token
  xcrun simctl terminate "$DEVICE" com.heyitsmejosh.cove 2> /dev/null || true
  SIMCTL_CHILD_COVE_OPEN=${COVE_OPEN:-} SIMCTL_CHILD_COVE_LOCAL=$URL SIMCTL_CHILD_COVE_TAB=$2 SIMCTL_CHILD_COVE_TOKEN=$3 xcrun simctl launch "$DEVICE" com.heyitsmejosh.cove > /dev/null
  sleep "${4:-12}"; xcrun simctl io "$DEVICE" screenshot "$OUT/$1.png"
}
shot door home ""
shot home home dev:u-ana 45   # the first signed-in start on a cold simulator is slow
shot friends friends dev:u-ana
shot chat chat dev:u-ana
shot events events dev:u-ana
shot groups groups dev:u-ana
COVE_OPEN=group shot group groups dev:u-ana 30   # the app was still starting at 12
COVE_OPEN=news shot news home dev:u-ana
COVE_OPEN=person shot person home dev:u-ana
