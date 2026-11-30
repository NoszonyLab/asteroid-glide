// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Window
import Nemo.DBus 2.0
import org.asteroid.controls
import org.asteroid.utils
import "Layouts.js" as Layouts

// Covers the screen while a field is written in: a gesture over the letters
// makes a word, a tap a letter.
Item {
    id: keyboard

    // The TextInput or TextEdit.
    property var editor

    property var root: Window.window ? Window.window.contentItem : null
    property var place: Layouts.place(width, height, DeviceSpecs.hasRoundScreen, DeviceSpecs.flatTireHeight,
                                      DeviceSpecs.borderGestureWidth)
    property string page: "letters"
    property var languages: []
    property var installed: []
    // The forms of the letter that was held, instead of the suggestions.
    property var alternates: []
    property string heldLetter: ""
    onAlternatesChanged: if (alternates.length === 0) heldLetter = ""
    property bool multiline: editor !== null && editor !== undefined && editor.lineCount !== undefined
    property int hints: editor && editor.inputMethodHints !== undefined ? editor.inputMethodHints : 0
    property bool numeric: (hints & (Qt.ImhDigitsOnly | Qt.ImhFormattedNumbersOnly | Qt.ImhDialableCharactersOnly)) !== 0
    property bool masked: editor && editor.echoMode !== undefined && editor.echoMode !== TextInput.Normal
    property bool secret: masked || (hints & (Qt.ImhHiddenText | Qt.ImhSensitiveData)) !== 0
    property bool quiet: secret || numeric || (hints & Qt.ImhNoPredictiveText) !== 0

    anchors.fill: parent
    z: 1000

    Component.onCompleted: {
        page = numeric ? "symbols" : "letters"
        if (!secret && !numeric)
            ask("Languages", [], takeLanguages)
        // Not at once: a page that is being pushed sets its gestures after
        // the field has got the focus.
        Qt.callLater(takeScreen)
    }
    Component.onDestruction: {
        gone = true
        giveScreen()
    }
    onRootChanged: Qt.callLater(takeScreen)

    // Above everything, and without the gestures of the system: one that
    // begins at the edge is for a letter.
    property var application: null
    property bool overrode: false
    property bool gone: false
    function takeScreen() {
        if (gone || !root || parent === root)
            return
        for (var item = editor; item && application === null; item = item.parent)
            if (item.overridesSystemGestures !== undefined)
                application = item
        if (application) {
            overrode = application.overridesSystemGestures
            application.overridesSystemGestures = true
        }
        parent = root
    }
    function giveScreen() {
        var target = application
        application = null
        if (target)
            target.overridesSystemGestures = overrode
    }

    // What the app wants meanwhile is what it gets back.
    Connections {
        target: keyboard.application
        function onOverridesSystemGesturesChanged() {
            if (keyboard.application && !keyboard.application.overridesSystemGestures) {
                keyboard.overrode = false
                keyboard.application.overridesSystemGestures = true
            }
        }
    }

    // Only closes: a key that also sends would be pressed by accident.
    function close() {
        act(function () {
            // A single word may be a password in a field that does not say so.
            if (/\S\s+\S/.test(editor.text))
                typing.finish()
            later = []
            // A tap on the field opens the keyboard again.
            editor.focus = false
        })
    }

    // Things are done in their order: what comes after a gesture waits for its
    // word, but not for ever.
    property int waiting: 0
    property int gestures: 0
    property var later: []

    function act(what) {
        if (waiting)
            later.push(what)
        else
            what()
    }

    function answered(number, words) {
        if (number !== waiting)
            return
        waiting = 0
        patience.stop()
        typing.swiped(words)
        while (!waiting && later.length > 0)
            later.shift()()
    }

    Timer {
        id: patience
        interval: 2000
        onTriggered: keyboard.answered(keyboard.waiting, [])
    }

    function ask(method, args, done, failed) {
        bus.typedCall(method, args.map(function (value) { return { "type": "s", "value": value } }),
                      function (answer) { if (done) done(answer) },
                      function (error, message) {
                          console.warn("glide:", method, message || error)
                          if (failed)
                              failed()
                      })
    }

    function takeLanguages(json) {
        var state = JSON.parse(json)
        languages = state.active
        installed = state.installed
    }

    // All of them, then each one alone.
    function nextLanguage(step) {
        if (secret || installed.length < 2)
            return
        var at = languages.length === 1 ? installed.indexOf(languages[0]) + 1 : 0
        at = (at + step + installed.length + 1) % (installed.length + 1)
        ask("SetLanguages", [at === 0 ? "" : installed[at - 1]], takeLanguages)
    }

    Typing {
        id: typing
        editor: keyboard.editor
        quiet: keyboard.quiet
        autoCapitals: !keyboard.secret && (keyboard.hints & Qt.ImhNoAutoUppercase) === 0
        onWrote: (word, previous) => keyboard.ask("Learn", [word, previous])
        onTyped: (word, taps, previous) => {
            keyboard.ask("Complete", [Layouts.forEngine(keyboard.place), word,
                                      Layouts.inUnits(keyboard.place, taps), previous], function (json) {
                typing.completed(word, JSON.parse(json))
            })
        }
    }

    DBusInterface {
        id: bus
        bus: DBus.SessionBus
        service: "org.asteroidos.Glide"
        path: "/org/asteroidos/Glide"
        iface: "org.asteroidos.Glide1"
    }

    Rectangle {
        anchors.fill: parent
        color: "black"
    }

    // Nothing below gets a touch that misses the keys.
    MouseArea { anchors.fill: parent; preventStealing: true }

    Row {
        id: bar
        anchors.horizontalCenter: parent.horizontalCenter
        y: keyboard.place.bar.y
        height: keyboard.place.bar.height
        spacing: keyboard.width * 0.01

        property bool forms: keyboard.alternates.length > 0
        property var words: forms
                            ? keyboard.alternates.map(function (letter) {
                                  return keyboard.capital ? letter.toUpperCase() : letter
                              })
                            : (typing.suggestions.length > 0 ? typing.suggestions
                               : keyboard.secret || keyboard.page !== "letters" ? [] : [".", ",", "?", "!"])
                              .concat(keyboard.multiline ? ["↵"] : [])

        Repeater {
            model: bar.words

            Label {
                width: keyboard.place.bar.width / Math.max(3, bar.words.length) - bar.spacing
                height: bar.height
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 12
                leftPadding: bar.forms ? Dims.l(0.6) : 0
                rightPadding: leftPadding
                font.pixelSize: Dims.l(bar.forms ? 7.5 : 6)
                textFormat: Text.PlainText
                opacity: choose.pressed || bar.forms ? 1 : 0.75
                text: modelData

                Rectangle {
                    z: -1
                    anchors.fill: parent
                    visible: bar.forms
                    radius: height / 4
                    color: choose.pressed ? "#5B8DEF" : "#48FFFFFF"
                }

                MouseArea {
                    id: choose
                    anchors.fill: parent
                    onClicked: {
                        var label = modelData, at = index
                        if (keyboard.alternates.length > 0) {
                            keyboard.chosen(keyboard.alternates[at])
                        } else if (label === "↵") {
                            keyboard.act(function () { typing.symbol("\n") })
                        } else if (typing.suggestions.length > 0) {
                            keyboard.act(function () { if (typing.suggestions[at] === label) typing.pick(at) })
                        } else {
                            keyboard.act(function () { typing.symbol(label) })
                        }
                    }
                }
            }
        }
    }

    Item {
        id: line
        x: keyboard.place.line.x
        y: keyboard.place.line.y
        width: keyboard.place.line.width
        height: keyboard.place.line.height

        // Not at the top of the screen, where touches are for the system.
        Icon {
            id: cross
            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
            width: Dims.l(10)
            height: width
            name: "ios-close"
        }

        MouseArea {
            anchors { left: parent.left; top: parent.top; bottom: parent.bottom; margins: -Dims.l(1) }
            width: Dims.l(14)
            onClicked: keyboard.close()
        }

        Item {
            anchors {
                left: cross.right; leftMargin: Dims.l(3)
                right: back.left; rightMargin: Dims.l(2)
                top: parent.top; bottom: parent.bottom
            }
            clip: true

            // Shows the end, where the cursor usually is.
            Text {
                id: shown
                anchors.verticalCenter: parent.verticalCenter
                x: Math.min(0, parent.width - width - 4)
                textFormat: Text.PlainText
                color: "white"
                font.pixelSize: Dims.l(6.5)
                text: {
                    if (!keyboard.editor)
                        return ""
                    var written = keyboard.editor.text.slice(0, keyboard.editor.cursorPosition)
                    return keyboard.masked ? written.replace(/./g, "•") : written.replace(/\n/g, " ↵ ")
                }
            }

            Rectangle {
                x: shown.x + shown.width + 1
                anchors.verticalCenter: parent.verticalCenter
                width: 2
                height: parent.height * 0.6
                color: "#5B8DEF"
            }

            MouseArea {
                anchors.fill: parent
                onClicked: keyboard.close()
            }
        }

        Icon {
            id: back
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            width: Dims.l(8)
            height: width
            name: "ios-backspace-outline"
        }

        MouseArea {
            anchors { right: parent.right; top: parent.top; bottom: parent.bottom; margins: -Dims.l(1) }
            width: Dims.l(18)
            property bool held: false
            onPressed: held = false
            onPressAndHold: {
                held = true
                keyboard.act(typing.backspaceWord)
                again.start()
            }
            onReleased: again.stop()
            onCanceled: again.stop()
            onClicked: if (!held) keyboard.act(typing.backspace)
        }

        Timer {
            id: again
            interval: 300
            repeat: true
            onTriggered: keyboard.act(typing.backspaceWord)
        }

        Rectangle {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: 1
            color: "#40FFFFFF"
        }
    }

    // Behind the letter whose forms are shown.
    Rectangle {
        id: mark
        property var key: Layouts.keys("letters", keyboard.place).find(function (key) {
            return key.label === keyboard.heldLetter
        })
        visible: keyboard.page === "letters" && key !== undefined
        width: keyboard.place.unit * 0.95
        height: keyboard.height * 0.12
        x: key ? key.x - width / 2 : 0
        y: key ? key.y - height / 2 : 0
        radius: width / 4
        color: "#5B8DEF"
    }

    Repeater {
        model: Layouts.keys(keyboard.page, keyboard.place)

        Label {
            x: modelData.x - width / 2
            y: modelData.y - height / 2
            font.pixelSize: Dims.l(7.5)
            color: touch.key === modelData.label && touch.pressed && !touch.gliding && !touch.held ? "#5B8DEF" : "white"
            text: typing.shift === 2 || (keyboard.page === "letters" && keyboard.capital)
                  ? modelData.label.toUpperCase() : modelData.label
        }
    }

    // Follows the text, which is no property of the typing.
    property bool capital: {
        var written = editor ? editor.text + editor.cursorPosition + editor.selectionStart : ""
        return typing.shift > 0 || (written !== "" && typing.capital())
    }

    Canvas {
        id: trail
        anchors.fill: parent
        renderStrategy: Canvas.Immediate
        onPaint: {
            var c = getContext("2d")
            c.clearRect(0, 0, width, height)
            if (touch.trace.length < 2 || !touch.gliding)
                return
            c.strokeStyle = "#80FFFFFF"
            c.lineWidth = 10
            c.lineCap = "round"
            c.lineJoin = "round"
            c.beginPath()
            c.moveTo(touch.trace[0][0], touch.trace[0][1])
            for (var i = 1; i < touch.trace.length; i++)
                c.lineTo(touch.trace[i][0], touch.trace[i][1])
            c.stroke()
        }
    }

    MouseArea {
        id: touch
        y: keyboard.place.keys.y
        width: keyboard.width
        height: keyboard.place.keys.height
        preventStealing: true

        property var trace: []
        property double began: 0
        property bool gliding: false
        property bool held: false
        property string key: ""

        function nearest(point) {
            return Layouts.nearest(keyboard.page, keyboard.place, point[0], point[1])
        }

        // Some watches have one, which gives a straight swipe from the left
        // border to the application.
        function isBackButton(path) {
            return path.length > 4 && path[0][0] <= 2 && path[path.length - 1][0] > keyboard.width * 0.55
                && path.every(function (point) { return Math.abs(point[1] - path[0][1]) < 0.5 })
        }

        function clear() {
            hold.stop()
            trace = []
            gliding = false
            key = ""
            trail.requestPaint()
        }

        onPressed: (mouse) => {
            keyboard.alternates = []
            began = Date.now()
            held = false
            gliding = false
            trace = [[mouse.x, mouse.y + y, 0]]
            key = nearest(trace[0]).label
            hold.restart()
        }

        onPositionChanged: (mouse) => {
            trace.push([mouse.x, mouse.y + y, Date.now() - began])
            if (!gliding && !held && keyboard.page === "letters" && !keyboard.secret && !keyboard.numeric) {
                var dx = mouse.x - trace[0][0], dy = mouse.y + y - trace[0][1]
                if (Math.sqrt(dx * dx + dy * dy) > keyboard.place.unit * 0.6) {
                    gliding = true
                    hold.stop()
                }
            }
            if (gliding)
                trail.requestPaint()
        }

        onReleased: {
            var path = trace
            if (isBackButton(path))
                keyboard.close()
            else if (gliding)
                keyboard.glided(path)
            else if (!held)
                keyboard.tapped(nearest(path[0]), path[0])
            clear()
        }
        onCanceled: clear()

        Timer {
            id: hold
            interval: 450
            onTriggered: {
                var list = Layouts.alternates[touch.key]
                if (keyboard.page !== "letters" || list === undefined)
                    return
                touch.held = true
                keyboard.alternates = list.split("").slice(0, 8)
                keyboard.heldLetter = touch.key
            }
        }
    }

    function glided(path) {
        var keys = Layouts.forEngine(place)
        var points = Layouts.inUnits(place, path)
        act(function () {
            var number = ++gestures
            waiting = number
            patience.restart()
            ask("Swipe", [keys, points, typing.previousForGesture()],
                function (json) { keyboard.answered(number, JSON.parse(json)) },
                function () { keyboard.answered(number, []) })
        })
    }

    function spaced() {
        act(function () { typing.space() })
        if (!numeric)
            page = "letters"
    }

    function tapped(key, point) {
        var letters = page === "letters"
        act(function () {
            if (letters)
                typing.letter(key.label, point[0], point[1])
            else
                typing.symbol(key.label)
        })
    }

    // Not in the bar, whose labels go with the alternates.
    function chosen(letter) {
        alternates = []
        act(function () {
            typing.letter(letter, 0, 0)
            typing.taps = []
        })
    }

    component Key: Item {
        id: button
        property string label
        property string iconName
        property bool lit: false
        signal clicked()

        width: keyboard.place.bottom.width * 0.19
        height: keyboard.place.bottom.height
        y: keyboard.place.bottom.y

        Label {
            anchors.centerIn: parent
            visible: button.label !== ""
            font.pixelSize: Dims.l(5.5)
            color: button.lit ? "#5B8DEF" : "white"
            text: button.label
        }

        Icon {
            anchors.centerIn: parent
            visible: button.iconName !== ""
            width: Dims.l(8)
            height: width
            name: button.iconName
            color: button.lit ? "#5B8DEF" : "white"
        }

        MouseArea { anchors.fill: parent; onClicked: button.clicked() }
    }

    // Shift among letters, the other symbols among symbols.
    Key {
        x: keyboard.place.bottom.x
        label: keyboard.page === "symbols" ? "1/2" : keyboard.page === "more" ? "2/2" : ""
        iconName: keyboard.page !== "letters" ? "" : typing.shift === 2 ? "ios-arrow-dropup-circle" : "ios-arrow-up"
        lit: keyboard.page === "letters" && keyboard.capital
        onClicked: {
            if (keyboard.page === "letters")
                keyboard.act(typing.turnShift)
            else
                keyboard.page = keyboard.page === "symbols" ? "more" : "symbols"
        }
    }

    Key {
        x: keyboard.place.bottom.x + keyboard.place.bottom.width * 0.185
        label: keyboard.page === "letters" ? "!#1" : "abc"
        onClicked: keyboard.page = keyboard.page === "letters" ? "symbols" : "letters"
    }

    // A tap is a space, a swipe is the next language.
    Rectangle {
        id: space
        x: keyboard.place.bottom.x + keyboard.place.bottom.width * 0.385
        y: keyboard.place.bottom.y + keyboard.place.bottom.height * 0.08
        width: keyboard.place.bottom.width * 0.4
        height: keyboard.place.bottom.height * 0.84
        radius: height / 4
        color: spaceTouch.pressed ? "#60FFFFFF" : "#28FFFFFF"

        Label {
            anchors.centerIn: parent
            font.pixelSize: Dims.l(4.8)
            opacity: 0.8
            text: keyboard.secret ? "" : keyboard.languages.join(" ").toUpperCase()
        }

        MouseArea {
            id: spaceTouch
            anchors.fill: parent
            preventStealing: true
            property real from: 0
            onPressed: (mouse) => from = mouse.x
            onReleased: (mouse) => {
                if (Math.abs(mouse.x - from) > width * 0.35)
                    keyboard.nextLanguage(mouse.x > from ? 1 : -1)
                else
                    keyboard.spaced()
            }
        }
    }

    Key {
        x: keyboard.place.bottom.x + keyboard.place.bottom.width * 0.81
        iconName: "ios-checkmark-circle-outline"
        onClicked: keyboard.close()
    }
}
