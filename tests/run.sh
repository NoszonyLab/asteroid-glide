#!/bin/sh
# Tests the keyboard on screens of different shapes. Needs the qml tool of Qt 6.
set -eu
cd "$(dirname "$0")"
qml=$(command -v qml6 || command -v qml-qt6 || ls /usr/lib/qt6/bin/qml)
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software LC_ALL=C.UTF-8
# width, height, shape, what a round screen lacks at the bottom
for screen in 450,450,round,0 320,290,round,30 320,320,square,0 368,448,square,0; do
    echo "$screen"
    timeout 120 "$qml" -I imports keyboard.qml -- "$screen"
done
