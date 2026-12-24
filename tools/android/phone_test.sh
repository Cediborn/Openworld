#!/bin/bash
# Tries the real Android app on the running emulator (called by phone-test.yml).
#   1. Starts it and kills it while it loads the farm, as a phone short of memory would.
#   2. Starts it again: everything has to be there. A picture and a memory reading at every stop.
# Writes everything to $OUT.
APK=$1
OUT=${OUT:-phone-test}
PKG=com.cediborn.openworld2
mkdir -p $OUT
log() { echo "[phone test] $*"; }

# A small screen: the emulator draws with the processor.
adb shell wm size 480x854
adb shell wm density 200
adb logcat -G 16M
adb shell settings put system screen_off_timeout 3600000
adb shell svc power stayon true
adb shell settings put secure immersive_mode_confirmations confirmed   # no "Viewing full screen" card over the game
adb shell settings put global hide_error_dialogs 1   # no "Pixel Launcher isn't responding" box over it either
adb install -r -g "$APK" || exit 1
ACT=$(adb shell cmd package resolve-activity --brief $PKG | tail -1 | tr -d '\r')
log "activity $ACT; $(adb shell getprop ro.build.version.release | tr -d '\r'); $(adb shell cat /proc/meminfo | head -3 | tr -d '\r' | tr '\n' ' ')"

start() {
  adb logcat -c; adb shell am start -n "$ACT" > /dev/null
  for i in $(seq 30); do [ -n "$(alive)" ] && return; sleep 1; done
  log "the app did not even start"
}
said() { adb logcat -d -s godot:V Godot:V godot4:V 2>/dev/null | grep -a DEVICECHECK | sed 's/.*DEVICECHECK //' | tr -d '\r'; }
alive() { adb shell pidof $PKG | tr -d '\r'; }
# shot <file>: the screen, with any of the system's own boxes sent away first. No key is pressed for
# that: ESC and Back pause the game, and a paused game loads nothing. (On so slow a machine the focus
# can stay with the launcher for the whole run although the game is on top of it and drawn.)
shot() {
  local f top
  f=$(adb shell dumpsys window 2>/dev/null | grep -m1 mCurrentFocus | tr -d '\r')
  case "$f" in *$PKG*) ;; *)
    top=$(adb shell dumpsys activity activities 2>/dev/null | grep -m1 topResumedActivity | tr -d '\r')
    log "the focus is on $f; on top is $top"
    adb shell am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS > /dev/null
    case "$top" in *$PKG*) ;; *) adb shell am start -n "$ACT" > /dev/null 2>&1 ;; esac   # (back in front; it is not started anew)
    sleep 2 ;;
  esac
  adb exec-out screencap -p > "$1"
}
mem() { adb shell dumpsys meminfo $PKG | tr -d '\r' | grep -E "TOTAL PSS|TOTAL RSS|Native Heap|GL mtrack|EGL mtrack|\.so mmap|Unknown" | head -8; }

# wait_for <text> <seconds>: gives up sooner if nothing at all happens for 5 minutes
wait_for() {
  local e=$((SECONDS+$2)) t0=$SECONDS last="" now next=$((SECONDS+20)) moved=$SECONDS
  while [ $SECONDS -lt $e ]; do
    if said | grep -qF "$1"; then return 0; fi
    now=$(said | tail -1)
    if [ "$now" != "$last" ]; then moved=$SECONDS; fi
    if [ $((SECONDS-moved)) -gt 300 ]; then log "nothing has moved for 5 minutes, waiting for '$1'"; return 3; fi
    if [ "$now" != "$last" ] || [ $SECONDS -gt $next ]; then
      log "$((SECONDS-t0)) s: $now | $(mem | grep -E 'TOTAL PSS' | tr -s ' ' | cut -c1-60) | $(adb shell cat /proc/meminfo | grep MemAvailable | tr -d '\r' | tr -s ' ')"
      last="$now"; next=$((SECONDS+60))
    fi
    if [ -z "$(alive)" ]; then log "the app is gone while waiting for '$1'"; return 2; fi
    sleep 2
  done
  log "timed out waiting for '$1'"; return 1
}

log "first launch, to be cut off in the middle"
start
wait_for "loading the farm and the wood" 1200
r=$?
shot $OUT/0_loading.png
said > $OUT/first_launch.txt; tail -3 $OUT/first_launch.txt
if [ $r != 0 ]; then adb logcat -d > $OUT/logcat_first.txt; fi
mem | tee $OUT/mem_loading.txt
if [ $r = 3 ]; then echo "FAIL stuck while loading" > $OUT/RESULT; exit 1; fi
adb shell am force-stop $PKG
sleep 3

log "second launch: everything has to be there"
start
wait_for "booted" 1200 || { adb logcat -d > $OUT/logcat.txt; adb exec-out screencap -p > $OUT/stuck.png; said | tail; echo "FAIL the app did not finish loading" > $OUT/RESULT; exit 1; }
seen=""
e=$((SECONDS+2700))
while [ $SECONDS -lt $e ]; do
  for s in $(said | grep -oE "^at [a-z]+" | cut -d' ' -f2); do
    case " $seen " in *" $s "*) ;; *)
      seen="$seen $s"
      shot $OUT/$(echo $seen | wc -w)_$s.png
      { echo "== $s"; mem; } >> $OUT/mem.txt
      log "$(said | grep "^at $s" | tail -1)" ;;
    esac
  done
  if said | grep -q "^DONE"; then break; fi
  if [ -z "$(alive)" ]; then log "THE APP CLOSED BY ITSELF"; echo "FAIL the app closed by itself after:$seen" > $OUT/RESULT; break; fi
  sleep 2
done
adb logcat -d > $OUT/logcat.txt
said > $OUT/said.txt
# Pictures that are all alike are not pictures of the game.
different=$(md5sum $OUT/*.png | cut -d' ' -f1 | sort -u | wc -l)
[ -f $OUT/RESULT ] || [ $different -ge 6 ] || echo "FAIL only $different different pictures: something lies over the game" > $OUT/RESULT
[ -f $OUT/RESULT ] || { if grep -q "^DONE fails=0" $OUT/said.txt; then echo "PASS" ; else echo "FAIL $(grep -c '^FAIL' $OUT/said.txt) checks"; fi > $OUT/RESULT; }
cat $OUT/said.txt | tail -60; cat $OUT/mem.txt; cat $OUT/RESULT
grep -q PASS $OUT/RESULT
