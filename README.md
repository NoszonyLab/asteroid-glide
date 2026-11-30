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

## How it works

The keyboard is QML and edits the field it is opened for. `qml-asteroid` is patched to open it in every
`TextField` and `TextArea`, in place of the handwriting panel, which has no recognizer in Qt 6.

`glided` turns gestures into words with the engine of
[glissando](https://github.com/x-vlad-x/glissando). It is started over D-Bus and exits a minute after the
last word.

The keyboard learns wherever a field does not say that it must not. The settings do not say it of Wi-Fi
passwords, so their words may be learned like others; images built with `layer/` mark them. What was learned is
in `~/.local/share/glide/user` of the user `ceres`. To delete it, run as that user:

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

To run the tests, use `cargo test -p glided` for the daemon and `tests/run.sh` for the keyboard.

## Credits

[glissando](https://github.com/x-vlad-x/glissando), whose engine decodes the gestures.

## License

GPL-3.0-or-later, see [`LICENSE.md`](LICENSE.md).
