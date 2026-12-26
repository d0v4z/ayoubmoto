#!/usr/bin/env bash
export OUT=$PWD/out; exec > "$OUT/run.log" 2>&1
sleep 20
for x in moto:app driver:driver admin:admin; do a=ayoub-${x%%:*}; p=com.ayoubmoto.${x##*:}
 timeout 90 adb install -r app/$a.apk; adb shell am start -W -n $p/com.ayoubmoto.app.MainActivity; sleep 14; adb exec-out screencap -p > "$OUT/live-$a.png"
 adb shell dumpsys package $p | grep -E "versionName|targetSdk" | head -2; adb shell input keyevent 3; sleep 2; done
adb logcat -d | grep -E "FATAL|ayoubmoto.*died|AndroidRuntime: " | tail -20 > "$OUT/crash.txt"; echo done > "$OUT/test.log"
