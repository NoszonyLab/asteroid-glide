FILESEXTRAPATHS:prepend := "${THISDIR}/files:"
SRC_URI += "file://0001-TextBase-use-the-gesture-keyboard.patch"

RDEPENDS:${PN} += "glide-keyboard"

PR:append = ".glide2"
