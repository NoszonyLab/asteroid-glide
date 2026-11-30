#!/bin/sh
# run.sh <qml-asteroid> <asteroid-settings>: tests the choice of keyboard with the patches of layer/, on trees
# at the commits of meta-asteroid. Needs Qt 6 with its tests and virtual keyboard, cmake and patch.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
glide=$(cd "$here/../.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cp -r "$1" "$tmp/qml"
cp -r "$2" "$tmp/settings"
cat "$glide"/layer/recipes-asteroid/qml-asteroid/files/*.patch | patch -s -p1 -d "$tmp/qml"
cat "$glide"/layer/recipes-asteroid/asteroid-settings/files/*.patch | patch -s -p1 -d "$tmp/settings"

cp -r "$here/imports" "$tmp/imports"
cp -r "$glide/tests/imports/Nemo/DBus" "$tmp/imports/Nemo/"
controls=$tmp/imports/org/asteroid/controls
mkdir -p "$controls"
{
    echo "module org.asteroid.controls"
    echo "singleton Dims 1.0 Dims.qml"
    for c in HandWritingKeyboard HandWritingPanel HighlightBar IconButton KeyboardChoice Label ListItem PageHeader \
             RemorseTimer SegmentedArc TextArea TextBase TextField; do
        echo "$c 1.0 $c.qml"
    done
    echo "Icon 1.0 Icon.qml"
} > "$controls/qmldir"
for c in $(sed -n 's/^.* \([A-Za-z]*\.qml\)$/\1/p' "$controls/qmldir"); do
    [ "$c" = Icon.qml ] || cp "$tmp/qml/src/controls/qml/$c" "$controls"
done
cp "$here/Icon.qml" "$controls"
mkdir "$tmp/test"
cp "$here"/*.qml "$tmp/settings/src/qml/KeyboardPage.qml" "$glide/keyboard/GlideSettings.qml" "$tmp/test"
# The entry of the settings, also without the page as it is with an older qml-asteroid
awk '/^                ListItem [{]/ { entry = "" }
     { entry = entry $0 "\n" }
     /id-keyboard-page/ { found = 1 }
     /^                [}]/ && found { print "import QtQuick\nimport org.asteroid.controls\n" entry; exit }' \
    "$tmp/settings/src/qml/main.qml" > "$tmp/test/Entry.qml"
mkdir "$tmp/test/older"
cp "$tmp/test/Entry.qml" "$tmp/test/older"
echo 'import QtQuick
Item { NoSuchType { } }' > "$tmp/test/older/KeyboardPage.qml"

cmake -S "$here" -B "$tmp/build" -DUTILS="$tmp/qml/src/utils/src" > "$tmp/log" && cmake --build "$tmp/build" >> "$tmp/log" 2>&1 \
    || { cat "$tmp/log"; exit 1; }
export LC_ALL=C.UTF-8 QT_FORCE_STDERR_LOGGING=1 QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
for recognizer in no yes; do
    echo "recognizer: $recognizer"
    [ "$recognizer" = no ] || cp -r "$here/recognizer/QtQuick" "$tmp/imports"
    RECOGNIZER=$recognizer timeout 120 "$tmp/build/tst" -import "$tmp/imports" -input "$tmp/test"
done
