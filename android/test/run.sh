#!/usr/bin/env bash
export OUT=$PWD/out SITE=$PWD
(cd android/test && node srv.mjs > "$OUT/server.log" 2>&1 &) ; sleep 8
adb reverse tcp:8799 tcp:8799
for a in ayoub-moto ayoub-driver ayoub-admin; do adb install -r -g apk/$a.apk; done
adb shell dumpsys deviceidle whitelist +com.ayoubmoto.driver >/dev/null
(cd android/test && timeout 600 node test.mjs) > "$OUT/test.log" 2>&1; echo "exit $?" >> "$OUT/test.log"
adb logcat -d | grep -E "Ayoub|AndroidRuntime" | tail -100 > "$OUT/crash.txt"; adb exec-out screencap -p > "$OUT/99-last.png"
tail -60 "$OUT/test.log"
