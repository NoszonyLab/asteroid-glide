SUMMARY = "Dictionaries for gesture typing"
HOMEPAGE = "https://github.com/NoszonyLab/asteroid-glide"
# Words from the Android word lists, pairs of words from the Leipzig Corpora Collection.
LICENSE = "Apache-2.0 & CC-BY-4.0"
LIC_FILES_CHKSUM = "file://dict/README.md;md5=5ded260d085a4f4b3020c6254c488d81"

WORDS = "https://raw.githubusercontent.com/openboard-team/openboard/v1.4.5/dictionaries"
CORPORA = "https://downloads.wortschatz-leipzig.de/corpora"
SRC_URI = "${GLIDE_SRC_URI};name=glide \
           ${WORDS}/en_US_wordlist.combined.gz;name=en-words;unpack=0 \
           ${WORDS}/pl_wordlist.combined.gz;name=pl-words;unpack=0 \
           ${CORPORA}/eng_news_2024_300K.tar.gz;name=en-corpus;unpack=0 \
           ${CORPORA}/pol_news_2024_300K.tar.gz;name=pl-corpus;unpack=0 \
"
SRC_URI[en-words.sha256sum] = "0f78dd455b532be169a23f233227b811fabced4b5bd7fc9c40cc05839793bcbd"
SRC_URI[pl-words.sha256sum] = "75a7a488e014ec3b9dbdb2527f09bca6bb28c250232d9ba50cb0ee1f8738ea45"
SRC_URI[en-corpus.sha256sum] = "355b11bb4f069f179004495938ce39ba1645eb1b86e2c3d27ffe4e03a011e154"
SRC_URI[pl-corpus.sha256sum] = "2ce05611708e58d7e78ee0304f715cf4b23c06c3b789bb13350db8967474d7e3"
SRCREV_glide = "${AUTOREV}"
SRCREV_FORMAT = "glide"
PV = "0.2.0+git"

inherit allarch python3native

do_compile() {
    build="${PYTHON} -I ${S}/dict/build-dict.py"
    $build ${UNPACKDIR}/en_US_wordlist.combined.gz ${UNPACKDIR}/eng_news_2024_300K.tar.gz ${B}/en.gld
    $build ${UNPACKDIR}/pl_wordlist.combined.gz ${UNPACKDIR}/pol_news_2024_300K.tar.gz ${B}/pl.gld
}

do_install() {
    install -d ${D}${datadir}/glide
    install -m 0644 ${B}/en.gld ${B}/pl.gld ${D}${datadir}/glide/
}

# One package for each language, and one that brings all of them.
PACKAGES = "${PN}-en ${PN}-pl ${PN}"
FILES:${PN}-en = "${datadir}/glide/en.gld"
FILES:${PN}-pl = "${datadir}/glide/pl.gld"
FILES:${PN} = ""
ALLOW_EMPTY:${PN} = "1"
RDEPENDS:${PN} = "${PN}-en ${PN}-pl"
