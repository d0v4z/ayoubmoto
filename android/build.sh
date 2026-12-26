#!/usr/bin/env bash
# Builds the three apps (customer, driver, admin) with only the Android SDK tools. Usage: build.sh OUT [test]
set -euo pipefail
OUT=$(realpath -m "$1"); cd "$(dirname "$0")"; TEST=${2:-}; mkdir -p "$OUT"
CODE=2; NAME=1.1
SDK=${ANDROID_HOME:?}; BT=$(ls -d "$SDK"/build-tools/3[4-6].* | grep -v rc | sort -V | tail -1); PF=$(ls -d "$SDK"/platforms/android-3[5-6] | sort -V | tail -1); JAR=$PF/android.jar
echo "tools $BT, platform $PF"
for F in customer driver admin; do
  W=$(mktemp -d); cp -r res "$W/res"; mkdir -p "$W/res/drawable-nodpi" "$W/gen" "$W/cls" "$W/dex"; rm -rf "$W/res/xml"; cp icons/$F.png "$W/res/drawable-xxhdpi/ic_fg.png"; mkdir -p "$W/res/drawable-xxxhdpi"; mv "$W/res/drawable-xxhdpi/ic_fg.png" "$W/res/drawable-xxxhdpi/"
  case $F in customer) PKG=com.ayoubmoto.app; L="Ayoub Moto"; S=/order; BG="#dc1a1f"; APK=ayoub-moto.apk; FGS=specialUse;; driver) PKG=com.ayoubmoto.driver; L="Ayoub Driver"; S=/driver; BG="#0d0c0d"; APK=ayoub-driver.apk; FGS="location|specialUse";; admin) PKG=com.ayoubmoto.admin; L="Ayoub Admin"; S=/admin; BG="#ffffff"; APK=ayoub-admin.apk; FGS=specialUse;; esac
  BASE=https://ayoubmoto.vercel.app; API=https://uzlgaitfdvprzfphberr.supabase.co/rest/v1/rpc/; T=false
  if [ -n "$TEST" ]; then BASE=http://localhost:8799; API=http://localhost:8799/rest/v1/rpc/; T=true; fi
  cat > "$W/res/values/app.xml" <<X
<?xml version="1.0" encoding="utf-8"?>
<resources><string name="app_name">$L</string><string name="role">$F</string><string name="start">$S</string><string name="apk">$APK</string><string name="base">$BASE</string><string name="api">$API</string><string name="api_key">sb_publishable_BR8Z7UgQWWT9h4SrDeAiIw_vnrzltJC</string><string name="version">$NAME</string><color name="bg">$BG</color><bool name="test">$T</bool></resources>
X
  sed -e "s/@PKG@/$PKG/;s/@CODE@/$CODE/;s/@NAME@/$NAME/;s/@CLEAR@/$T/;s/@FGS@/$FGS/;s/@BOOT@/$([ $F = admin ] && echo true || echo false)/" AndroidManifest.xml > "$W/m.xml"
  if [ $F = driver ]; then sed -i -e 's/<!--DRIVER//;s/DRIVER-->//' "$W/m.xml"; fi
  if [ $F != customer ]; then sed -i -e 's/<!--WORK//;s/WORK-->//' "$W/m.xml"; fi
  "$BT/aapt2" compile --dir "$W/res" -o "$W/res.zip"
  "$BT/aapt2" link -I "$JAR" --manifest "$W/m.xml" --custom-package com.ayoubmoto.app --java "$W/gen" -o "$W/a.apk" "$W/res.zip" -0 wav
  javac -nowarn -source 11 -target 11 -XDstringConcat=inline -classpath "$JAR" -d "$W/cls" $(find src "$W/gen" -name '*.java') 2>&1 | grep -v -E "^(warning|Note)" || true
  [ -f "$W/cls/com/ayoubmoto/app/MainActivity.class" ]
  "$BT/d8" --release --min-api 26 --lib "$JAR" --output "$W/dex" $(find "$W/cls" -name '*.class')
  (cd "$W/dex" && zip -q "$W/a.apk" classes.dex)
  "$BT/zipalign" -f -p 4 "$W/a.apk" "$OUT/$APK"
  if [ -n "$TEST" ]; then
    [ -f /tmp/t.jks ] || keytool -genkeypair -keystore /tmp/t.jks -storepass android -keypass android -alias t -keyalg RSA -validity 999 -dname CN=t >/dev/null 2>&1
    "$BT/apksigner" sign --ks /tmp/t.jks --ks-pass pass:android "$OUT/$APK"
  fi
  "$BT/aapt2" dump badging "$OUT/$APK" | grep -E "^package|targetSdk"
done
[ -n "$TEST" ] || cp "$BT/lib/apksigner.jar" "$OUT/"
