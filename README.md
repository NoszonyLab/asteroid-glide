# asteroid-glide

A gesture keyboard for [AsteroidOS](https://asteroidos.org) watches: glide over the letters of a word
instead of tapping them one by one.

| Gesture | Symbols | Accented letters |
|---|---|---|
| ![A gesture over the letters](docs/glide.png) | ![Digits and symbols](docs/symbols.png) | ![Forms of a letter above the text](docs/accents.png) |

- letters without marks are enough: `zolw` gives `żółw`
- Polish and English at the same time, or one of them
- suggestions, taps with completion, digits and symbols, accented letters on hold
- works in every text field of AsteroidOS
- offline; learns words on the watch only, and nothing from password fields

## Requirements

- AsteroidOS with Qt 6, on a round or a square screen of any size.
- 18 MB of free space. The daemon takes about 5 MB of memory, for a minute after the last word.
- The `asteroid-settings` package replaces the one of the system. It is newer than that of some nightlies,
  for example of `sturgeon`.
- [asteroid-phone-link](https://github.com/NoszonyLab/asteroid-phone-link) has an `asteroid-settings` of its
  own, and only one of the two can be installed. A build with both layers has one with both changes. With that
  of phone-link, the keyboard treats Wi-Fi passwords as text: it starts them with a capital and may learn their
  words. With this one, the *Internet* page is missing. To go from that of phone-link to this one, use
  `opkg install --force-downgrade`.

## Install

Build the packages as described below and install them on the watch:

```sh
opkg install glide-dict*.ipk glided_*.ipk glide-keyboard_*.ipk libasteroidapp6-2_*.ipk asteroid-settings_*.ipk
```

Restart the watch afterwards.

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
`asteroid-settings` is patched to mark the Wi-Fi passwords.

`glided` turns gestures into words with the engine of
[glissando](https://github.com/x-vlad-x/glissando). It is started over D-Bus and exits a minute after the
last word. Learned words are in `~/.local/share/glide`.

## Build

Add `layer/` to `bblayers.conf` of an AsteroidOS build and run:

```sh
bitbake glide-keyboard qml-asteroid asteroid-settings
```

The recipes build the last commit on `main`. The packages are in `tmp/deploy/ipk/`. For another language
see [`dict/README.md`](dict/README.md).

To run the tests, use `cargo test -p glided` for the daemon and `tests/run.sh` for the keyboard.

## Credits

[glissando](https://github.com/x-vlad-x/glissando), whose engine decodes the gestures.

## License

GPL-3.0-or-later, see [`LICENSE.md`](LICENSE.md).
