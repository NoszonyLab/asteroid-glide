// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import Nemo.DBus 2.0
import org.asteroid.controls

// The options of the keyboard, a page of the settings.
Item {
    id: page

    property int depth
    property var pop
    property var languages: []
    property var installed: []
    property string problem: ""

    function tr(english, polish) {
        return Qt.locale().name.startsWith("pl") ? polish : english
    }

    function name(code) {
        // Qt says of which country.
        var name = code === "en" ? "English" : Qt.locale(code).nativeLanguageName
        return name ? name.charAt(0).toUpperCase() + name.slice(1) : code
    }

    function ask(method, args, done) {
        problem = ""
        bus.typedCall(method, args, done, function (error, message) {
            console.warn("glide:", method, message || error)
            problem = page.tr("That did not work", "Nie udało się")
        })
    }

    function take(json) {
        var state = JSON.parse(json)
        languages = state.active
        installed = state.installed
    }

    function choose(code) {
        ask("SetLanguages", [{ "type": "s", "value": code }], take)
    }

    Component.onCompleted: ask("Languages", [], take)

    DBusInterface {
        id: bus
        bus: DBus.SessionBus
        service: "org.asteroidos.Glide"
        path: "/org/asteroidos/Glide"
        iface: "org.asteroidos.Glide1"
    }

    Flickable {
        anchors.fill: parent
        contentHeight: column.height

        Column {
            id: column
            width: parent.width

            Item { width: parent.width; height: Dims.h(20) }

            ListItem {
                visible: page.installed.length > 1
                title: page.tr("All languages", "Wszystkie języki")
                iconName: page.languages.length > 1 ? "ios-radio-button-on" : "ios-radio-button-off"
                labelFontSize: Dims.l(7)
                onClicked: page.choose("")
            }

            Repeater {
                model: page.installed

                ListItem {
                    title: page.name(modelData)
                    iconName: page.languages.length === 1 && page.languages[0] === modelData
                              ? "ios-radio-button-on" : "ios-radio-button-off"
                    labelFontSize: Dims.l(7)
                    onClicked: page.choose(modelData)
                }
            }

            ListItem {
                id: forget
                property bool done: false
                title: done ? page.tr("Forgotten", "Zapomniane") : page.tr("Forget words", "Zapomnij słowa")
                iconName: done ? "ios-checkmark" : "ios-trash-outline"
                labelFontSize: Dims.l(7)
                onClicked: if (!done) sure.start()
            }

            Label {
                width: parent.width * 0.8
                anchors.horizontalCenter: parent.horizontalCenter
                visible: text !== ""
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                font.pixelSize: Dims.l(6)
                text: page.problem
            }

            Item { width: parent.width; height: Dims.h(20) }
        }
    }

    PageHeader {
        text: page.tr("Gestures", "Gesty")
    }

    RemorseTimer {
        id: sure
        action: page.tr("Forgetting learned words", "Zapominanie słów")
        cancelText: page.tr("Tap to cancel", "Dotknij, aby anulować")
        onTriggered: page.ask("Forget", [], function () { forget.done = true })
    }
}
