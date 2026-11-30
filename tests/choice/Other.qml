import QtQuick
import Nemo.Configuration

Item {
    property var editor
    property string which: "other"
    Component.onCompleted: Store.made++
}
