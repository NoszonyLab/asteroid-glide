pragma Singleton
import QtQuick

QtObject {
    property var values: ({})
    // How often Other.qml was made
    property int made: 0
    function set(key, value) {
        var next = Object.assign({}, values)
        next[key] = value
        values = next
    }
}
