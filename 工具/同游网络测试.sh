#!/bin/bash
set -eu
export DREAM_TEST=1 SYNC=$(mktemp -d)
echo "$SYNC"
pids=()
start_peer() {
 HOME="$SYNC/$1" XDG_DATA_HOME="$SYNC/$1/data" "${GODOT:-godot}" --headless --max-fps 30 --script 工具/同游网络测试.gd -- "$1" >"$SYNC/$1.log" 2>&1 &
 pids+=("$!")
}
start_peer host
sleep 1
for name in move drop a b c d e; do start_peer "$name"; done
sleep 3
start_peer ninth
sleep 2
touch "$SYNC/leave"
sleep 1
start_peer replacement
result=0
for pid in "${pids[@]}"; do wait "$pid" || result=1; done
cat "$SYNC"/*.log
exit "$result"
