#!/bin/bash
# package.sh <output directory>: the packages, built with the SDK
set -euo pipefail
cd "$(dirname "$0")/.."
# shellcheck source=/dev/null
. "$ASTEROID_SDK_ENV"

# From the environment above.
: "${sdk_work:?}"
out=$1
packages=.github/packages
files=layer/recipes-glide/glided/files
patches=$PWD/layer/recipes-asteroid
version=$(sdk_version layer/recipes-glide/glided/glided_git.bb)

# The daemon
root=$sdk_work/root-glided
sdk_cargo -p glided --target-dir "$sdk_work/cargo"
install -Dm 755 -t "$root/usr/bin" "$sdk_work/cargo/armv7-unknown-linux-gnueabihf/release/glided"
install -Dm 644 -t "$root/usr/lib/systemd/user" $files/glided.service
install -Dm 644 -t "$root/usr/share/dbus-1/services" $files/org.asteroidos.Glide.service
sdk_licenses "$root" glided daemon/Cargo.toml
sdk_text "$root" glided COPYING
sdk_ipk $packages/glided "$root" "$version" "$out"

# The keyboard
root=$sdk_work/root-keyboard
install -Dm 644 -t "$root/usr/lib/qml/org/asteroid/glide" keyboard/qmldir keyboard/*.qml keyboard/*.js
install -Dm 644 -t "$root/usr/share/asteroid-keyboards" keyboard/glide.conf
sdk_text "$root" glide-keyboard COPYING
sdk_ipk $packages/glide-keyboard "$root" "$version" "$out"

# The dictionaries, a package for each language and one that brings all of them
recipe=layer/recipes-glide/glide-dict/glide-dict_git.bb
sum() { sed -n "s/^SRC_URI\[$1.sha256sum\] = \"\(.*\)\"/\1/p" $recipe; }
url() { sed -n "s/^$1 = \"\(.*\)\"/\1/p" $recipe; }
dictionary() {
    local language=$1 words=$2 corpus=$3 root=$sdk_work/root-dict-$1
    sdk_fetch "$(sum "$language-words")" "$(url WORDS)/$words" "$sdk_work/$words"
    sdk_fetch "$(sum "$language-corpus")" "$(url CORPORA)/$corpus" "$sdk_work/$corpus"
    install -d "$root/usr/share/glide"
    /usr/bin/python3 -I dict/build-dict.py "$sdk_work/$words" "$sdk_work/$corpus" "$root/usr/share/glide/$language.gld"
    sdk_text "$root" "glide-dict-$language" dict/README.md dict/Apache-2.0.txt
    sdk_ipk "$packages/glide-dict-$language" "$root" "$version" "$out"
}
dictionary en en_US_wordlist.combined.gz eng_news_2024_300K.tar.gz
dictionary pl pl_wordlist.combined.gz pol_news_2024_300K.tar.gz
mkdir "$sdk_work/root-dict"
sdk_ipk $packages/glide-dict "$sdk_work/root-dict" "$version" "$out"

# The revision of the Yocto package; with .1 behind it, this one is above it and below the next.
patched() {
    local revision
    revision=$(sed -n 's/^PR:append = "\(\.glide[0-9]*\)"$/\1/p' "$patches/$1/$1_git.bbappend")
    echo "${revision:?}"
}

# The part of AsteroidOS that opens the keyboard; the commit is that of meta-asteroid.
qml_asteroid=c1905485d4aa22f964273e93a62ef23c27a7754b
sdk_git https://github.com/AsteroidOS/qml-asteroid.git $qml_asteroid "$sdk_work/qml-asteroid"
git -C "$sdk_work/qml-asteroid" apply "$patches"/qml-asteroid/files/*.patch
revision=$(patched qml-asteroid)
root=$sdk_work/root-qml-asteroid
sdk_cmake "$sdk_work/qml-asteroid" "$sdk_work/build-qml-asteroid" "$root"
# What is in the development package
rm -r "${root:?}"/usr/{bin,include,lib/cmake,lib/pkgconfig,share/asteroidapp}
rm "${root:?}/usr/lib/libasteroidapp6.so"
rmdir "$root/usr/share"
# The licenses: LGPL, GPL of some files, and the notices of those under BSD and MIT
notices=$sdk_work/notices.txt
(cd "$sdk_work/qml-asteroid" && grep -rlZ Redistribution src | LC_ALL=C sort -z |
    while IFS= read -r -d '' file; do echo "$file"; sed '/\*\//q' "$file"; done
    sed -n '/<copyright>/,/<\/copyright>/p' wayland-protocols/asteroid-gestures-unstable-v1.xml) > "$notices"
grep -q 'Permission is hereby granted' "$notices"
cp COPYING "$sdk_work/GPL-3.0.txt"
echo "https://github.com/AsteroidOS/qml-asteroid, commit $qml_asteroid, with the patches in
layer/recipes-asteroid/qml-asteroid/files of https://github.com/NoszonyLab/asteroid-glide, commit $(git rev-parse HEAD)" > "$sdk_work/source.txt"
sdk_text "$root" libasteroidapp6-2 "$sdk_work/qml-asteroid/COPYING" "$sdk_work/GPL-3.0.txt" "$notices" "$sdk_work/source.txt"
sdk_ipk $packages/libasteroidapp6-2 "$root" "r1$revision.1" "$out"
