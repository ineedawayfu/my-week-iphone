#!/bin/bash
# Opens the simulator build on an iPhone 17 and takes pictures into shots/.
set -euo pipefail
cd "$(dirname "$0")"; mkdir -p shots; ID=app.weekcalendar.myweek
xcrun simctl list devices available | grep -m1 'iPhone 17 (' || xcrun simctl list devices available
D=$(xcrun simctl list devices available | grep -m1 'iPhone 17 (' | grep -oE '[0-9A-F-]{36}')
xcrun simctl boot "$D"; xcrun simctl bootstatus "$D" -b >/dev/null
xcrun simctl install "$D" build/sim/MyWeek.app
snap() { SIMCTL_CHILD_TEST_JS="$2" xcrun simctl launch --terminate-running-process "$D" $ID; sleep "${3:-8}"; xcrun simctl io "$D" screenshot "shots/$1.png"; }
V="const \$=i=>document.getElementById(i);"
snap first "" 25
snap form "$V \$('add').click();\$('f-short').value='GYM';\$('f-what').value='Leg day';"
snap added "$V \$('add').click();\$('f-short').value='GYM';\$('f-start').value='16:00';\$('f-end').value='17:30';\$('form').requestSubmit();"
snap kept ""                                   # started again: the event must still be there
snap school "$V \$('sync').click();\$('u-school').value='Berlin';\$('u-school').oninput();" 12   # asks the real WebUntis
xcrun simctl ui "$D" appearance dark; snap dark ""
xcrun simctl terminate "$D" $ID; xcrun simctl io "$D" screenshot shots/home.png; xcrun simctl shutdown "$D"
