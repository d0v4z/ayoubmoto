#!/usr/bin/env bash
# Runs on the virtual phone: installs the three apps, goes through a whole order, and hands over pictures and results.
export OUT=$PWD/out SITE=$PWD
hand() { { set +x; } 2>/dev/null; rm -rf /tmp/h && cp -r "$OUT" /tmp/h && (cd /tmp/h && git init -q && git checkout -q -b phone-test && git add -A && git -c user.name=build -c user.email=build@users.noreply.github.com commit -qm "Phone test of ${GITHUB_SHA} $1" && timeout 60 git push -q -f "$PUSH" phone-test) >/dev/null 2>&1; set -x; }
exec > "$OUT/run.log" 2>&1
set -x
cd android/test; nohup node srv.mjs > "$OUT/server.log" 2>&1 < /dev/null & SRV=$!
cd "$SITE"; sleep 8; curl -s -m 5 localhost:8799/rest/v1/rpc/ay_public -d '{}' | head -c 100
timeout 20 adb shell settings put global hide_error_dialogs 1
sleep 25
timeout 30 adb reverse tcp:8799 tcp:8799
for a in ayoub-moto ayoub-driver ayoub-admin; do timeout 90 adb install -r -g apk/$a.apk; done
timeout 20 adb shell dumpsys deviceidle whitelist +com.ayoubmoto.driver
hand started
(cd android/test && timeout -k 5 480 node test.mjs < /dev/null) > "$OUT/test.log" 2>&1; echo "exit $?" >> "$OUT/test.log"
timeout 20 adb logcat -d > /tmp/lc; grep -E "Ayoub|AndroidRuntime|ayoubmoto" /tmp/lc | tail -200 > "$OUT/crash.txt"; timeout 20 adb exec-out screencap -p > "$OUT/99-last.png"
kill -9 $SRV

exit 0
