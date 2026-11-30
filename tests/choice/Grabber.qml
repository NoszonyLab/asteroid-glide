import QtQuick

Item {
    property var editor
    property string which: "grabber"
    Component.onCompleted: editor.focus = false
}
