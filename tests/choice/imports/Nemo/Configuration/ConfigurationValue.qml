import QtQuick

// As the real one: all with the same key have the same value.
QtObject {
    id: entry
    property string key
    property var defaultValue
    property var value: stored()
    property bool taking: false
    function stored() { return Store.values[key] === undefined ? defaultValue : Store.values[key] }
    onValueChanged: if (!taking && key !== "" && Store.values[key] !== value && value !== defaultValue) Store.set(key, value)
    property var follow: Connections {
        target: Store
        function onValuesChanged() {
            entry.taking = true
            entry.value = entry.stored()
            entry.taking = false
        }
    }
}
