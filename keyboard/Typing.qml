// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick

// What happens to the text. It is changed in the field itself, so this works
// with any TextInput or TextEdit.
QtObject {
    id: typing

    property var editor
    // Nothing of what is written is learned, or asked about.
    property bool quiet: false
    property bool autoCapitals: true
    // -1: one small letter, 0: as the sentence wants it, 1: one capital,
    // 2: all capitals
    property int shift: 0
    // Whether the shift was turned at this place, where a sentence begins: one
    // letter, small or capital, is for this place only.
    property bool here: false
    // The last word of a gesture: { start, lead, trail, words, chosen }
    property var gesture: null
    // Where the letters of the word at the cursor were tapped.
    property var taps: []
    // Whether the word at the cursor was written here.
    property bool written: false
    property var suggestions: []
    // Whether the space before the cursor came with a suggestion.
    property bool ownSpace: false

    signal wrote(string word, string previous)
    signal typed(string word, var taps, string previous)

    property Connections changes: Connections {
        target: typing.editor
        function onTextChanged() { typing.moved() }
        function onCursorPositionChanged() { typing.moved() }
        function onSelectionStartChanged() { typing.moved() }
    }

    function moved() {
        if (here)
            usedShift()
    }

    function before() {
        return editor ? String(editor.text).slice(0, editor.cursorPosition) : ""
    }

    function startsSentence(text) {
        return /(^|[.!?…]\s+|\n\s*)$/.test(text)
    }

    // Before what the next letter replaces.
    function ahead() {
        return editor ? String(editor.text).slice(0, Math.min(editor.cursorPosition, editor.selectionStart)) : ""
    }

    function wantsCapital(text) {
        return autoCapitals && startsSentence(text)
    }

    function capital() {
        return shift > 0 || (shift === 0 && wantsCapital(ahead()))
    }

    // The space that a gesture puts before its word.
    function leadAfter(text) {
        return text === "" || /[\s("„«\/@#-]$/.test(text) ? "" : " "
    }

    // From what the keys show to the next: small, one capital, all capitals.
    function turnShift() {
        var text = ahead()
        var wanted = wantsCapital(text)
        // After a full stop, only a gesture begins a sentence.
        var begins = wantsCapital(text + leadAfter(text))
        shift = !capital() ? 1 : shift === 1 && (here || !wanted) ? 2 : wanted || (here && begins) ? -1 : 0
        here = begins
    }

    function upper(word) {
        return word.charAt(0).toUpperCase() + word.slice(1)
    }

    // Small where the sentence wants a capital: even a name is, but not NATO.
    function lower(words) {
        return words.map(function (word) {
            var rest = word.slice(1)
            return rest === rest.toLowerCase() ? word.charAt(0).toLowerCase() + rest : word
        }).filter(function (word, index, all) { return all.indexOf(word) === index })
    }

    function wordBefore(text) {
        var found = /[^\s.,;:!?()"„”«»…\/]+$/.exec(text)
        return found ? found[0] : ""
    }

    // The word before that one, unless another sentence begins.
    function previous(text) {
        var found = /([^\s.,;:!?()"„”«»…\/]+)\s+$/.exec(text)
        return found ? found[1] : ""
    }

    function insideWord() {
        return /[^\s.,;:!?()"„”«»…\/]/.test(editor.text.charAt(editor.cursorPosition))
    }

    function removeSelection() {
        if (editor.selectionStart === editor.selectionEnd)
            return false
        editor.remove(editor.selectionStart, editor.selectionEnd)
        forget()
        return true
    }

    // Returns whether all of it went in: the field may have a limit.
    function insert(text) {
        var at = editor.cursorPosition
        editor.insert(at, text)
        ownSpace = false
        return editor.cursorPosition === at + text.length
            && editor.text.slice(at, editor.cursorPosition) === text
    }

    function usedShift() {
        if (shift !== 2)
            shift = 0
        here = false
    }

    function forget() {
        gesture = null
        taps = []
        written = false
        suggestions = []
    }

    function plain(word) {
        return /^[^\d@#$%&*_=+<>|\\\[\]{}~^]+$/.test(word)
    }

    function plainPrevious(text) {
        var found = /(\S+)\s+$/.exec(text)
        var word = previous(text)
        return found && word === found[1].replace(/^[„"«(]+/, "") && plain(word) ? word : ""
    }

    // The word at the cursor is done. It is learned if it stands alone: next
    // to digits and symbols it may be a part of a password or an address.
    function finish() {
        var text = before()
        var token = /\S*$/.exec(text)[0]
        var found = /^[„"«(]*([^\s.,;:!?()"„”«»…\/]+)[.,;:!?)"”»…]*$/.exec(token)
        if (written && !quiet && found && plain(found[1]))
            wrote(found[1], plainPrevious(text.slice(0, text.length - token.length)))
        forget()
    }

    function previousForGesture() {
        if (quiet)
            return ""
        var text = before()
        var word = wordBefore(text)
        if (word === "")
            return plainPrevious(text)
        return plain(word) ? word : ""
    }

    function swiped(words) {
        if (!editor || words.length === 0)
            return
        var state = shift
        if (!removeSelection())
            finish()
        var text = before()
        var lead = leadAfter(text)
        var trail = insideWord() ? " " : ""
        var wanted = wantsCapital(text + lead)
        var cases = state === 2 ? words.map(function (word) { return word.toUpperCase() })
                    : state > 0 || (wanted && state === 0) ? words.map(upper)
                    : wanted ? lower(words) : words
        usedShift()
        if (!insert(lead + cases[0] + trail))
            return
        editor.cursorPosition -= trail.length
        gesture = {
            "start": editor.cursorPosition - cases[0].length, "lead": lead, "trail": trail,
            "words": cases, "chosen": 0
        }
        written = true
        suggestions = cases.slice(1, 4)
    }

    function gestureAtCursor() {
        return gesture !== null
            && editor.cursorPosition === gesture.start + gesture.words[gesture.chosen].length
            && editor.text.slice(gesture.start, editor.cursorPosition) === gesture.words[gesture.chosen]
    }

    function letter(character, x, y) {
        if (!editor)
            return
        var up = capital()
        if (!removeSelection() && gestureAtCursor()) {
            finish()
            insert(" ")
        }
        gesture = null
        if (/(^|\s)[„"«(]*$/.test(before()))
            written = true
        insert(up ? character.toUpperCase() : character)
        usedShift()
        taps = taps.concat([[x, y]])
        suggestions = []
        ask()
    }

    function ask() {
        if (quiet || insideWord())
            return
        var text = before()
        var word = wordBefore(text)
        if (word !== "")
            typed(word, taps.length === word.length ? taps : [], plainPrevious(text.slice(0, text.length - word.length)))
    }

    function completed(word, words) {
        var text = before()
        // Too late if the text has changed since.
        if (gesture !== null || wordBefore(text) !== word)
            return
        // The word was begun small although the sentence wants a capital.
        if (written && word.charAt(0) !== word.charAt(0).toUpperCase()
                && wantsCapital(text.slice(0, text.length - word.length)))
            words = lower(words).filter(function (other) { return other !== word })
        suggestions = words.slice(0, 3)
    }

    function symbol(text) {
        if (!editor)
            return
        var over = removeSelection()
        if (/^\s$/.test(text)) {
            var past = !over && gestureAtCursor() && gesture.trail !== "" && text === " "
            finish()
            if (past) {
                editor.cursorPosition += 1
                return
            }
        } else {
            // Not the end of the word yet: more may follow.
            var kept = written
            forget()
            written = kept
            if (ownSpace && /^[.,?!:;)]$/.test(text) && before().endsWith(" "))
                editor.remove(editor.cursorPosition - 1, editor.cursorPosition)
        }
        insert(text)
        usedShift()
    }

    function space() {
        symbol(" ")
    }

    // One of the suggestions: in place of the gesture, or of the typed letters.
    function pick(index) {
        var word = suggestions[index]
        if (word === undefined)
            return
        if (gestureAtCursor()) {
            var now = gesture
            editor.remove(now.start, editor.cursorPosition)
            if (!insert(word)) {
                forget()
                return
            }
            gesture = Object.assign({}, now, { "chosen": now.words.indexOf(word) })
            suggestions = now.words.filter(function (other) { return other !== word }).slice(0, 3)
            return
        }
        var typedWord = wordBefore(before())
        editor.remove(editor.cursorPosition - typedWord.length, editor.cursorPosition)
        if (!insert(word)) {
            insert(typedWord)
            forget()
            return
        }
        written = true
        finish()
        insert(" ")
        ownSpace = true
    }

    function backspace() {
        if (!editor)
            return
        if (removeSelection())
            return
        if (gestureAtCursor()) {
            // A gesture is taken back as a whole.
            var now = gesture
            editor.remove(now.start - now.lead.length, editor.cursorPosition + now.trail.length)
            forget()
            return
        }
        if (editor.cursorPosition > 0) {
            var at = editor.cursorPosition
            var pair = at > 1 && /[\uDC00-\uDFFF]/.test(editor.text.charAt(at - 1))
            editor.remove(at - (pair ? 2 : 1), at)
        }
        gesture = null
        taps = taps.slice(0, -1)
        suggestions = []
        if (wordBefore(before()) === "")
            written = false
        ask()
    }

    function backspaceWord() {
        if (!editor)
            return
        if (removeSelection())
            return
        var text = before()
        editor.remove(text.replace(/\s*\S+\s*$/, "").length, text.length)
        forget()
    }
}
