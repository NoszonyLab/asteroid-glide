# asteroid-glide

A gesture keyboard for [AsteroidOS](https://asteroidos.org) watches: glide over the letters of a word
instead of tapping them one by one.

| Gesture | Symbols | Accented letters |
|---|---|---|
| ![A gesture over the letters](docs/glide.png) | ![Digits and symbols](docs/symbols.png) | ![The letter z is held, its forms are above the text](docs/accents.png) |
| **Square screen** | **Rectangular screen** | **Round screen with a flat bottom** |
| ![A gesture on a square screen](docs/square.png) | ![A gesture on a rectangular screen](docs/rectangular.png) | ![A gesture on a round screen without its bottom](docs/flat-tire.png) |

- letters without marks are enough: `zolw` gives `żółw`
- Polish and English at the same time, or one of them
- suggestions, taps with completion, digits and symbols, accented letters on hold
- works in every text field of AsteroidOS
- offline; learns words on the watch only, and nothing from fields marked as passwords

## Requirements

- AsteroidOS with Qt 6, on a round or a square screen of any size.
- 18 MB of free space. The daemon takes about 5 MB of memory, for a minute after the last word.

## Install

Build the packages as described below and install them on the watch:

```sh
opkg install glide-dict*.ipk glided_*.ipk glide-keyboard_*.ipk libasteroidapp6-2_*.ipk
```

Restart the watch afterwards. An `asteroid-settings` that was built here earlier can stay. It marks the Wi-Fi
passwords until a newer one of the system replaces it.

## Use

| | |
|---|---|
| Glide over the letters | a word; three other guesses are above the text |
| Tap a letter | that letter |
| Hold a letter | its accented forms, above the text |
| `!#1`, `1/2`, `abc` | symbols, more symbols, letters |
| Arrow | one capital, then all capitals; where a sentence begins, one small letter first |
| Swipe on the space bar | next language |
| Backspace | the last word of a gesture, or a letter; hold for whole words |
| ✕, ✓, a tap on the text or the back button | closes the keyboard, and nothing else |

## Choice of keyboard

Images built with `layer/` have a page *Keyboard* in the settings, with the keyboards that are installed and the
options of the chosen one: here the languages, and forgetting the learned words. Elsewhere the first one is used, or
the one that is set, as the user `ceres`:

```sh
dconf write /org/asteroidos/settings/keyboard "'glide'"  # "'asteroid'" for handwriting
```

The next field that is opened uses it, without a restart. A keyboard that is missing or does not load gives way to the
next one.

A keyboard announces itself with a file in `/usr/share/asteroid-keyboards`, named after its id:

```ini
[Keyboard]
Name=Gestures
Name[pl]=Gesty
Qml=/usr/lib/qml/org/asteroid/glide/GlideKeyboard.qml
Settings=/usr/lib/qml/org/asteroid/glide/GlideSettings.qml
```

`Qml` is an item with a property `editor`, the field it writes in. `Settings`, a page with the properties `depth` and
`pop`, may be left out.

## How it works

The keyboard is QML and edits the field it is opened for. `qml-asteroid` is patched to open the chosen keyboard in
every `TextField` and `TextArea`. The handwriting panel of AsteroidOS can be chosen where it has a recognizer, which
Qt 6 does not bring.

`glided` turns gestures into words with the engine of
[glissando](https://github.com/x-vlad-x/glissando). It is started over D-Bus and exits a minute after the
last word.

The keyboard learns wherever a field does not say that it must not. The settings do not say it of Wi-Fi
passwords, so their words may be learned like others; images built with `layer/` mark them. What was learned is
in `~/.local/share/glide/user` of the user `ceres`. *Forget words* in the options deletes it, and so does, as that
user:

```sh
systemctl --user stop glided
rm -r ~/.local/share/glide/user
```

## Build

Add `layer/` to `bblayers.conf` of an AsteroidOS build and run:

```sh
bitbake glide-keyboard qml-asteroid
```

The recipes build the last commit on `main`. The packages are in `tmp/deploy/ipk/`. For another language
see [`dict/README.md`](dict/README.md).

To run the tests, use `cargo test -p glided` for the daemon, `tests/run.sh` for the keyboard and
`tests/choice/run.sh` for the choice of keyboard.

## Credits

[glissando](https://github.com/x-vlad-x/glissando), whose engine decodes the gestures.

## License

GPL-3.0-or-later, see [`LICENSE.md`](LICENSE.md).
