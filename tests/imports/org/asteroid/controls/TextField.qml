import QtQuick

// Opens the keyboard as the patched TextBase does.
FocusScope {
    property alias text: input.text
    property alias echoMode: input.echoMode
    property alias inputMethodHints: input.inputMethodHints
    property alias maximumLength: input.maximumLength
    property var editor: input

    implicitHeight: 60

    TextInput {
        id: input
        focus: true
    }

    Loader {
        property bool wanted: input.activeFocus && input.visible && input.enabled && !input.readOnly
        onWantedChanged: {
            if (wanted)
                setSource(Qt.resolvedUrl("../../../../../keyboard/GlideKeyboard.qml"), { "editor": input })
            else
                source = ""
        }
    }
}
