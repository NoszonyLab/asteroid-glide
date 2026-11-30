FILESEXTRAPATHS:prepend := "${THISDIR}/files:"
SRC_URI += "file://0001-A-choice-of-keyboard.patch"

RDEPENDS:${PN} += "glide-keyboard (>= 0.2.0) nemo-qml-plugin-configuration"

PR:append = ".glide3"
