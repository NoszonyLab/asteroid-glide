// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library

var pages = {
    "letters": ["qwertyuiop", "asdfghjkl", "zxcvbnm"],
    "symbols": ["1234567890", "@#$%&*()/", "-'\":;,.?!"],
    "more": [["€", "£", "zł", "¥", "°", "§", "©", "™", "•", "±"], "[]{}<>\\|~", "^_=+…„”«»"]
}

var alternates = {
    "a": "ąáàâäãåæ", "c": "ćčç", "d": "ďđ", "e": "ęéèêëě", "g": "ğ", "i": "íìîïı", "l": "łľ",
    "n": "ńñň", "o": "óòôöõøœ", "r": "ř", "s": "śšşß", "t": "ťţ", "u": "úùûüů", "y": "ýÿ", "z": "żźž"
}

function row(page, index) {
    var labels = pages[page][index]
    return typeof labels === "string" ? labels.split("") : labels
}

// Where everything is on a screen of this size. A round one may lack its
// bottom, the tire; the top strip belongs to the system.
function place(width, height, round, tire, strip) {
    // Not shown yet, but nothing may be divided by zero.
    width = Math.max(1, width)
    height = Math.max(1, height)
    var full = height + tire

    // How wide the screen is at a height.
    function chord(y) {
        if (!round)
            return width
        var off = (y - full / 2) / (full / 2)
        return width * Math.sqrt(Math.max(0, 1 - off * off))
    }

    function box(top, bottom, part) {
        var wide = Math.min(chord((top + bottom) / 2) * part, width * 0.96)
        return { "x": (width - wide) / 2, "y": top, "width": wide, "height": bottom - top }
    }

    var rows = [0.407, 0.559, 0.711].map(function (middle, index) {
        var y = middle * height
        return { "y": y, "step": Math.min(width * 0.122, chord(y) * 0.975 / [10, 9, 7][index]) }
    })
    return {
        "width": width,
        "unit": rows[0].step,
        "rows": rows,
        "bar": box(Math.max(height * 0.1, width * strip), height * 0.21, 0.86),
        "line": box(height * 0.21, height * 0.32, 0.906),
        "keys": { "y": height * 0.33, "height": height * 0.457 },
        "bottom": box(height * 0.795, height * 0.92, 0.86),
        // The widest row of symbols must fit, too.
        "step": function (index, count) {
            return Math.min(rows[index].step, chord(rows[index].y) * 0.975 / count)
        }
    }
}

// All keys of a page: label, and the middle of the key.
function keys(page, place) {
    var all = []
    for (var r = 0; r < 3; r++) {
        var labels = row(page, r)
        var step = place.step(r, labels.length)
        for (var i = 0; i < labels.length; i++)
            all.push({
                "label": labels[i],
                "x": place.width / 2 + (i - (labels.length - 1) / 2) * step,
                "y": place.rows[r].y
            })
    }
    return all
}

// Rows count more than columns: the keys are higher than wide.
function nearest(page, place, x, y) {
    var best = null, distance = Infinity
    keys(page, place).forEach(function (key) {
        var d = Math.pow(key.x - x, 2) + Math.pow((key.y - y) * 0.7, 2)
        if (d < distance) {
            distance = d
            best = key
        }
    })
    return best
}

// For the engine, which counts in widths of a key.
function inUnits(place, points) {
    return points.map(function (point) {
        return point.map(function (number, index) {
            return index < 2 ? (number / place.unit).toFixed(3) : number
        }).join(",")
    }).join(";")
}

function forEngine(place) {
    return keys("letters", place).map(function (key) {
        return key.label + "," + inUnits(place, [[key.x, key.y]])
    }).join(";")
}
