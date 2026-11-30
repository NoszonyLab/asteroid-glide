SUMMARY = "Gesture typing daemon for AsteroidOS"
HOMEPAGE = "https://github.com/NoszonyLab/asteroid-glide"
LICENSE = "GPL-3.0-or-later"
LIC_FILES_CHKSUM = "file://COPYING;md5=1ebbd3e34237af26da5dc08a4e440464"

SRC_URI = "${GLIDE_SRC_URI} \
           file://glided.service \
           file://org.asteroidos.Glide.service \
"
SRCREV = "${AUTOREV}"
PV = "0.2.0+git"
require glided-crates.inc

inherit cargo

CARGO_BUILD_FLAGS += "-p glided"

RDEPENDS:${PN} += "glide-dict"

do_install:append() {
    install -Dm 0644 ${UNPACKDIR}/glided.service ${D}${systemd_user_unitdir}/glided.service
    install -Dm 0644 ${UNPACKDIR}/org.asteroidos.Glide.service \
        ${D}${datadir}/dbus-1/services/org.asteroidos.Glide.service
}

FILES:${PN} += "${systemd_user_unitdir} ${datadir}/dbus-1"
