FILESEXTRAPATHS:prepend := "${THISDIR}/files:"
SRC_URI += "file://0001-WiFiConnectionDialog-mark-the-passwords.patch \
            file://0003-A-page-for-the-keyboards.patch \
"

PR:append = ".glide2"

# The patch has the texts in English and Polish. In other languages they are English until
# somebody translates them; without this they would be their identifiers.
python keyboard_texts() {
    import glob, os, re
    i18n = os.path.join(d.getVar('S'), 'i18n')
    with open(os.path.join(i18n, '%s.en_GB.ts' % d.getVar('BPN')), encoding='utf-8') as f:
        messages = re.findall(r' *<message id="id-keyboard-[a-z]+">.*?</message>\n', f.read(), re.S)
    for ts in glob.glob(os.path.join(i18n, '*.ts')):
        with open(ts, encoding='utf-8') as f:
            text = f.read()
        new = ''.join(m for m in messages if re.search('"id-keyboard-[a-z]+"', m).group(0) not in text)
        if new:
            with open(ts, 'w', encoding='utf-8') as f:
                f.write(text.replace('</context>', new + '</context>', 1))
}
do_patch[postfuncs] += "keyboard_texts"
