pragma Singleton
import QtQuick
import org.asteroid.utils

QtObject {
    function l(number) { return number / 100 * Math.min(DeviceSpecs.width, DeviceSpecs.height + DeviceSpecs.flatTireHeight) }
}
