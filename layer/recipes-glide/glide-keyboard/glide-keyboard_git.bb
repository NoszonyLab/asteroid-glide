SUMMARY = "Gesture keyboard for AsteroidOS"
HOMEPAGE = "https://github.com/NoszonyLab/asteroid-glide"
LICENSE = "GPL-3.0-or-later"
LIC_FILES_CHKSUM = "file://COPYING;md5=1ebbd3e34237af26da5dc08a4e440464"

SRC_URI = "${GLIDE_SRC_URI}"
SRCREV = "${AUTOREV}"
PV = "0.2.0+git"

inherit allarch

RDEPENDS:${PN} += "glided (>= 0.2.0) nemo-qml-plugin-dbus"

do_install() {
    install -d ${D}/usr/lib/qml/org/asteroid/glide
    install -m 0644 ${S}/keyboard/qmldir ${S}/keyboard/*.qml ${S}/keyboard/*.js ${D}/usr/lib/qml/org/asteroid/glide/
    install -Dm 0644 ${S}/keyboard/glide.conf ${D}${datadir}/asteroid-keyboards/glide.conf
}

FILES:${PN} = "/usr/lib/qml/org/asteroid/glide ${datadir}/asteroid-keyboards"
