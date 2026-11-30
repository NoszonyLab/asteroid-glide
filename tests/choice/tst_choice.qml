import QtQuick
import QtTest
import Files
import Nemo.Configuration
import org.asteroid.controls
import org.asteroid.utils

Item {
    id: root
    width: 450
    height: 450

    readonly property string key: "/org/asteroidos/settings/keyboard"

    function announce(id, file, more) {
        Files.write(id + ".conf", "[Keyboard]\nName=" + id + "\nQml=" + Qt.resolvedUrl(file).toString().replace("file://", "") + "\n" + (more || ""))
    }

    function find(item, wanted) {
        if (wanted(item))
            return item
        for (var child of item.children) {
            var found = find(child, wanted)
            if (found)
                return found
        }
        return null
    }

    // The keyboard that is open in a field
    function open(field) {
        var found = find(field, function (item) { return item.which !== undefined })
        return found ? found.which : ""
    }

    TextField { id: field; width: 300 }
    TextArea { id: area; y: 100; width: 300; height: 100 }
    HandWritingKeyboard { id: panel }

    KeyboardChoice { id: choice }

    TestCase {
        name: "Choice"
        when: windowShown

        function init() {
            field.editor.focus = false
            area.editor.focus = false
            Files.clear()
            Files.setLocale("en_GB")
            Store.values = {}
            Store.made = 0
        }

        function write(what) {
            what.editor.forceActiveFocus()
            wait(0)
            return open(what)
        }

        function blur(what) {
            what.editor.focus = false
            compare(open(what), "")
        }

        function test_none() {
            compare(write(field), "")
            compare(Keyboards.installed().length, 0)
        }

        function test_the_only_one() {
            announce("good", "Good.qml")
            compare(write(field), "good")
            compare(find(field, function (item) { return item.which !== undefined }).editor, field.editor)
            blur(field)
            compare(write(area), "good")
            blur(area)
        }

        function test_order_and_choice() {
            announce("b", "Good.qml")
            announce("a", "Other.qml")
            compare(write(field), "other")
            blur(field)
            choice.value = "b"
            compare(write(field), "good")
            // The open one stays, the next field has the new one.
            choice.value = "a"
            compare(open(field), "good")
            blur(field)
            compare(write(field), "other")
            blur(field)
        }

        function test_a_removed_one_gives_way_and_comes_back() {
            announce("a", "Other.qml")
            choice.value = "b"
            compare(write(field), "other")
            blur(field)
            announce("b", "Good.qml")
            compare(write(field), "good")
            blur(field)
            compare(choice.value, "b")
        }

        function test_a_broken_one_gives_way_data() {
            return [{ tag: "does not load", file: "Broken.qml" }, { tag: "is no keyboard", file: "Stranger.qml" }]
        }

        function test_a_broken_one_gives_way(data) {
            announce("a", "Other.qml")
            announce("b", data.file)
            announce("c", "Good.qml")
            choice.value = "b"
            compare(write(field), "good")
            blur(field)
            // After the last one comes the first.
            choice.value = "c"
            announce("c", data.file)
            compare(write(field), "other")
            blur(field)
            // A missing one gives way to the one after its place.
            Files.clear()
            announce("a", "Other.qml")
            announce("c", "Good.qml")
            choice.value = "b"
            compare(write(field), "good")
            blur(field)
            Files.clear()
            announce("b", data.file)
            compare(write(field), "")
            verify(find(field, function (item) { return item.wanted !== undefined }).source.toString() === "")
            blur(field)
        }

        function test_one_that_takes_the_focus_is_closed() {
            announce("a", "Grabber.qml")
            compare(write(field), "")
            announce("a", "Good.qml")
            compare(write(field), "good")
            blur(field)
        }

        function test_an_id_that_begins_another() {
            announce("a", "Good.qml")
            announce("a-b", "Other.qml")
            compare(Keyboards.installed().map(function (keyboard) { return keyboard.id }), ["a", "a-b"])
            choice.value = "a"
            compare(write(field), "good")
            blur(field)
            choice.value = "a-b"
            compare(write(field), "other")
            blur(field)
        }

        function test_none_after_one_that_takes_the_focus() {
            announce("a", "Grabber.qml")
            announce("b", "Other.qml")
            compare(write(field), "")
            compare(Store.made, 0)
        }

        function test_a_quick_change_of_focus() {
            announce("a", "Good.qml")
            field.editor.forceActiveFocus()
            area.editor.forceActiveFocus()
            wait(0)
            compare(open(field), "")
            compare(open(area), "good")
            field.editor.forceActiveFocus()
            field.editor.focus = false
            wait(0)
            compare(open(field), "")
            compare(open(area), "")
        }

        function test_the_files() {
            announce("one", "Good.qml", "Name[pl]=Jeden, ładny\nSettings=" + Qt.resolvedUrl("Options.qml").toString().replace("file://", ""))
            announce("two", "Missing.qml")
            Files.write("three.conf", "nonsense")
            Files.write("four.conf", "[Keyboard]\nQml=Good.qml\n")
            Files.write("five.txt", "[Keyboard]\nQml=" + Qt.resolvedUrl("Good.qml").toString().replace("file://", "") + "\n")
            Files.write("seven.conf", "[Keyboard]\nName[pl_PL]=Siedem\nName[pl]=Nie\nQml=" + Qt.resolvedUrl("Good.qml").toString().replace("file://", "") + "\n")
            announce("asteroid", "Good.qml")
            announce("six", "Good.qml", "Settings=/nowhere.qml\n")
            var all = Keyboards.installed()
            compare(all.map(function (keyboard) { return keyboard.id }), ["one", "seven", "six"])
            compare(all[0].name, "one")
            compare(all[0].settings, Qt.resolvedUrl("Options.qml").toString())
            compare(all[1].name, "seven")
            compare(all[2].settings, "")
            Files.setLocale("pl_PL")
            compare(Keyboards.installed()[0].name, "Jeden, ładny")
            compare(Keyboards.installed()[1].name, "Siedem")
        }

        function test_handwriting() {
            announce("a", "Good.qml")
            verify(!choice.isHandwriting())
            choice.value = "asteroid"
            compare(choice.hasRecognizer(), Files.recognizer)
            compare(choice.isHandwriting(), Files.recognizer)
            compare(write(field), Files.recognizer ? "" : "good")
            blur(field)
            choice.value = "a"
            verify(!choice.isHandwriting())
            Files.clear()
            compare(choice.isHandwriting(), Files.recognizer)
        }

        function test_the_panel_follows() {
            announce("a", "Good.qml")
            choice.value = "a"
            var loader = panel.children[0]
            compare([panel.width, panel.height, loader.width, loader.height], [450, 450, 450, 450])
            verify(!loader.active)
            choice.value = "asteroid"
            compare(loader.active, Files.recognizer)
            compare(loader.status, Files.recognizer ? Loader.Ready : Loader.Null)
            choice.value = "a"
            verify(!loader.active)
        }

        function test_not_for_what_cannot_be_written_in() {
            announce("a", "Good.qml")
            field.readOnly = true
            compare(write(field), "")
            field.readOnly = false
            wait(0)
            compare(open(field), "good")
            field.visible = false
            compare(open(field), "")
            field.visible = true
        }
    }
}
