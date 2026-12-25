#!/bin/bash
# run_one.sh "<test> [args]" <label>: one test, in its own user folder; stops at once if the test's own script dies
t="$1"; L=$2; n=$(echo "$t" | tr '/ ' '__' | tr -d ':'); log=/tmp/log_$L/$n.log
export XDG_DATA_HOME=$(mktemp -d)
timeout ${TMO:-900} ~/godot/godot --headless --path . -s res://tests/$t > $log 2>&1 &
p=$!; dead=0
while kill -0 $p 2>/dev/null; do
  sleep 3
  if grep -A1 "SCRIPT ERROR" $log | grep -q "res://tests/\|GDScript::reload"; then sleep 5; if kill -0 $p 2>/dev/null; then dead=1; pkill -P $p; kill $p 2>/dev/null; fi; break; fi
done
wait $p; c=$?
[ $dead = 1 ] && c=DEAD
f=$(grep -cE "^FAIL|SCRIPT ERROR|handle_crash" $log); echo "$c fails=$f $t" >> /tmp/log_$L/RESULTS; rm -rf $XDG_DATA_HOME
