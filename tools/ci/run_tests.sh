#!/bin/bash
# Runs one group of the game's tests (tools/ci/tests.txt), headless, one after the other:
#   tools/ci/run_tests.sh <group>
#
# Every test has its own time limit: one whose script breaks does not end by itself, the game
# it started just goes on running (23 Dec 2026: two and a half hours, no build).
# A test that fails is run once more. The build servers stall now and then, and some tests
# watch movement frame by frame. One that only passes the second time is put on the run as a
# warning, to be looked into; one that fails twice fails the build. The rest of the group
# still runs, so that one build shows everything that is wrong.
here=$(cd "$(dirname "$0")" && pwd)
godot=${GODOT:-$HOME/godot/godot}
list=${TESTS:-$here/tests.txt}
cd "$here/../../game" || exit 2
bad=()
ran=0

one() {   # <minutes> <test and arguments>
  local minutes=$1; shift
  # shellcheck disable=SC2086
  timeout -k 20 "${minutes}m" "$godot" --headless --path . -s res://tests/$* < /dev/null 2>&1 | tee /tmp/test.log
  return "${PIPESTATUS[0]}"
}

while IFS='|' read -r group minutes test; do
  group=$(echo $group); minutes=$(echo $minutes); test=$(echo $test)
  case "$group" in ''|'#'*) continue;; esac
  [ "$group" = "$1" ] || continue
  ran=$((ran + 1))
  t0=$SECONDS
  echo "::group::$test"
  if one "$minutes" "$test"; then how=passed; else
    grep -m 5 "^FAIL\|SCRIPT ERROR" /tmp/test.log > /tmp/why.log
    echo "::warning title=Failed once, running it again::$test $(tr '\n' ' ' < /tmp/why.log | cut -c1-300)"
    if one "$minutes" "$test"; then how="passed the second time"; else how=FAILED; fi
  fi
  echo "::endgroup::"
  echo "$how: $test ($((SECONDS - t0)) s)"
  if [ "$how" = FAILED ]; then
    bad+=("$test")
    grep -m 8 "^FAIL\|SCRIPT ERROR" -A 1 /tmp/test.log
    echo "::error title=Test failed twice::$test $(grep -m 4 "^FAIL\|SCRIPT ERROR" /tmp/test.log | tr '\n' ' ' | cut -c1-400)"
  fi
done < "$list"

echo "$ran tests in group $1, ${#bad[@]} failed: ${bad[*]}"
[ $ran -gt 0 ] && [ ${#bad[@]} -eq 0 ]
