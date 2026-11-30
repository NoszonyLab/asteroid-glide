import QtQuick
import QtTest
import Files
import Nemo.Configuration
import org.asteroid.controls

Item {
    id: root
    width: 450
    height: 450

    // As in the settings
    QtObject {
        id: layerStack
        property var pushed: null
        function push(component) { pushed = component }
    }

    Component { id: pageComponent; KeyboardPage { anchors.fill: parent } }
    Component { id: glideComponent; GlideSettings { anchors.fill: parent } }

    function path(file) { return Qt.resolvedUrl(file).toString().replace("file://", "") }

    function all(item, wanted, found) {
        found = found || []
        if (wanted(item))
            found.push(item)
        for (var child of item.children)
            all(child, wanted, found)
        return found
    }

    function rows(page) {
        return all(page, function (item) { return item.iconName !== undefined && item.title !== undefined && item.visible })
    }

    function titles(page) { return rows(page).map(function (row) { return row.title }) }

    function chosen(page) {
        return rows(page).filter(function (row) { return row.iconName === "ios-radio-button-on" }).map(function (row) { return row.title })
    }

    TestCase {
        name: "Page"
        when: windowShown

        property var page: null

        function init() {
            Files.clear()
            Files.setLocale("en_GB")
            Store.values = {}
            layerStack.pushed = null
        }

        function cleanup() {
            if (page)
                page.destroy()
            page = null
        }

        function test_none() {
            page = pageComponent.createObject(root)
            compare(rows(page).length, Files.recognizer ? 1 : 0)
            compare(all(page, function (item) { return item.text === "id-keyboard-none" })[0].visible, !Files.recognizer)
        }

        function test_one_with_options() {
            Files.write("a.conf", "[Keyboard]\nName=A\nQml=" + path("Good.qml") + "\nSettings=" + path("Options.qml") + "\n")
            page = pageComponent.createObject(root)
            compare(titles(page), (Files.recognizer ? ["A", "id-keyboard-handwriting"] : ["A"]).concat(["id-keyboard-options"]))
            compare(chosen(page), ["A"])
            rows(page).pop().clicked()
            compare(layerStack.pushed.status, Component.Ready)
        }

        function test_options_that_do_not_load() {
            Files.write("a.conf", "[Keyboard]\nName=A\nQml=" + path("Good.qml") + "\nSettings=" + path("Broken.qml") + "\n")
            page = pageComponent.createObject(root)
            verify(titles(page).indexOf("id-keyboard-options") < 0)
        }

        function test_choose() {
            Files.write("a.conf", "[Keyboard]\nName=A\nQml=" + path("Good.qml") + "\nSettings=" + path("Options.qml") + "\n")
            Files.write("b.conf", "[Keyboard]\nName=B\nQml=" + path("Other.qml") + "\n")
            page = pageComponent.createObject(root)
            compare(chosen(page), ["A"])
            rows(page)[1].clicked()
            compare(Store.values["/org/asteroidos/settings/keyboard"], "b")
            compare(chosen(page), ["B"])
            verify(titles(page).indexOf("id-keyboard-options") < 0)
            rows(page)[0].clicked()
            compare(chosen(page), ["A"])
            if (Files.recognizer) {
                rows(page)[2].clicked()
                compare(chosen(page), ["id-keyboard-handwriting"])
            }
        }

        function test_one_that_is_gone_is_not_chosen() {
            Files.write("a.conf", "[Keyboard]\nName=A\nQml=" + path("Good.qml") + "\n")
            Store.set("/org/asteroidos/settings/keyboard", "gone")
            page = pageComponent.createObject(root)
            compare(chosen(page), ["A"])
            page.destroy()
            page = null
            Store.set("/org/asteroidos/settings/keyboard", "asteroid")
            page = pageComponent.createObject(root)
            compare(chosen(page), [Files.recognizer ? "id-keyboard-handwriting" : "A"])
        }

        function test_entry() {
            var component = Qt.createComponent("Entry.qml")
            compare(component.errorString(), "")
            page = component.createObject(root)
            verify(page.visible)
            compare(page.title, "id-keyboard-page")
            page.clicked()
            compare(layerStack.pushed.status, Component.Ready)
        }

        function test_no_entry_with_an_older_qml_asteroid() {
            page = Qt.createComponent("older/Entry.qml").createObject(root)
            verify(page !== null)
            verify(!page.visible)
        }

        function test_options_of_glide() {
            page = glideComponent.createObject(root)
            compare(titles(page), ["All languages", "English", "Polski", "Forget words"])
            compare(chosen(page), ["All languages"])
            rows(page)[2].clicked()
            compare(chosen(page), ["Polski"])
            rows(page)[0].clicked()
            compare(chosen(page), ["All languages"])
            var bus = page.resources.filter(function (item) { return item.typedCall !== undefined })[0]
            bus.log = []
            rows(page)[3].clicked()
            var sure = all(page, function (item) { return item.countdownSeconds !== undefined })[0]
            compare(bus.log, [])
            sure.triggered()
            compare(bus.log, ["Forget []"])
            compare(rows(page)[3].title, "Forgotten")
            rows(page)[3].clicked()
            compare(sure.opacity, 0)
            bus.failing = true
            rows(page)[1].clicked()
            verify(all(page, function (item) { return item.text === "That did not work" })[0].visible)
        }

        function test_options_of_glide_in_polish() {
            Files.setLocale("pl_PL")
            page = glideComponent.createObject(root)
            compare(titles(page), ["Wszystkie języki", "English", "Polski", "Zapomnij słowa"])
        }
    }
}
