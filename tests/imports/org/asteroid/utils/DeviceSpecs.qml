pragma Singleton
import QtQuick

// The screen of the test: arguments of tests/run.sh.
QtObject {
    property var screen: Qt.application.arguments.slice(-1)[0].split(",")
    property int width: Number(screen[0])
    property int height: Number(screen[1])
    property bool hasRoundScreen: screen[2] === "round"
    property int flatTireHeight: Number(screen[3])
    property real borderGestureWidth: 0.1
}
