#!/bin/bash
# Emulator smoke test for the release APK: open the app, start a fast from the
# Puasa tab and check that the stopwatch notification appears. Prints any crash.
APK="$1"
PKG=com.faris.puasa_gerak
adb install -r "$APK"
adb shell pm grant $PKG android.permission.POST_NOTIFICATIONS || true
# The app asks for exact alarms on first start by opening system settings.
adb shell appops set $PKG SCHEDULE_EXACT_ALARM allow || true
adb logcat -c
adb shell am start -W -n $PKG/.MainActivity || true
sleep 25

# Tap the first on-screen node whose text/description starts with $1.
tap() {
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb pull /sdcard/ui.xml ui.xml >/dev/null 2>&1
  local xy
  xy=$(python3 - "$1" "${2:-prefix}" <<'PY'
import re, sys, xml.etree.ElementTree as ET
want, exact = sys.argv[1], sys.argv[2] == 'exact'
hits = []
for n in ET.parse('ui.xml').iter('node'):
    for k in ('text', 'content-desc'):
        first = (n.get(k) or '').strip().split('\n')[0]
        if (first == want) if exact else first.startswith(want):
            x1, y1, x2, y2 = map(int, re.findall(r'\d+', n.get('bounds')))
            hits.append(((x1 + x2) // 2, (y1 + y2) // 2))
if hits:
    # Exact labels: take the lowest one on screen (the bottom navigation bar).
    x, y = max(hits, key=lambda h: h[1]) if exact else hits[0]
    print(x, y)
PY
)
  if [ -z "$xy" ]; then echo "NOT FOUND: $1"; grep -o '\(text\|content-desc\)="[^"]\+"' ui.xml | head -60; return 1; fi
  echo "tap $1 at $xy"; adb shell input tap $xy; sleep 3
}

# Leave the "Alarms & reminders" settings page if it still opened.
adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb pull /sdcard/ui.xml ui.xml >/dev/null 2>&1
if grep -q "Alarms &amp; reminders" ui.xml; then adb shell input keyevent KEYCODE_BACK; sleep 3; fi

ok=1
tap "Puasa" exact || ok=0
found=0
for i in 1 2 3 4; do
  if tap "Mulai puasa"; then found=1; break; fi
  adb shell input swipe 540 1600 540 700 300; sleep 2
done
[ $found = 1 ] || ok=0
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
