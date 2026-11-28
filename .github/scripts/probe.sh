#!/bin/bash
# Emulator smoke test for the release APK: open the app, start a fast from the
# Puasa tab and check that the stopwatch notification appears. Prints any crash.
APK="$1"
PKG=com.faris.puasa_gerak
adb install -r "$APK"
adb shell pm grant $PKG android.permission.POST_NOTIFICATIONS || true
adb logcat -c
adb shell am start -W -n $PKG/.MainActivity || true
sleep 25

# Tap the first on-screen node whose text/description starts with $1.
tap() {
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb pull /sdcard/ui.xml ui.xml >/dev/null 2>&1
  local xy
  xy=$(python3 - "$1" <<'PY'
import re, sys, xml.etree.ElementTree as ET
want = sys.argv[1]
for n in ET.parse('ui.xml').iter('node'):
    for k in ('text', 'content-desc'):
        v = (n.get(k) or '').strip()
        if v.split('\n')[0].startswith(want):
            x1, y1, x2, y2 = map(int, re.findall(r'\d+', n.get('bounds')))
            print((x1 + x2) // 2, (y1 + y2) // 2)
            sys.exit(0)
PY
)
  if [ -z "$xy" ]; then echo "NOT FOUND: $1"; grep -o 'content-desc="[^"]*"' ui.xml | head -40; return 1; fi
  echo "tap $1 at $xy"; adb shell input tap $xy; sleep 3
}

ok=1
tap "Puasa" || ok=0
tap "Mulai puasa" || ok=0
sleep 5
adb shell dumpsys notification --noredact > notif.txt
echo "===== OUR NOTIFICATIONS ====="
grep -A12 "pkg=$PKG" notif.txt | head -60
if ! grep -q "pkg=$PKG.*id=4201\|id=4201.*pkg=$PKG" notif.txt; then
  echo "STOPWATCH NOTIFICATION MISSING"; ok=0
fi

adb logcat -d -b crash > crash.txt || true
echo "===== CRASH BUFFER ====="; cat crash.txt
echo "===== APP ERRORS ====="
adb logcat -d | grep -E "AndroidRuntime|FastNotification|puasa_gerak.*(E|W) |MethodChannel" | tail -80
if grep -q "FATAL EXCEPTION" crash.txt; then echo "App crashed"; ok=0; fi
[ $ok = 1 ] || exit 1
