#!/usr/bin/env python3
"""Make an Android 14 Qualcomm ims.apk link against Android 17.

ims-ext-common renamed QtiVideoCallDataUsage.getLteDataUsage() to
getWwanDataUsage(); it is the only framework reference that no longer resolves.

usage: patch_ims_a17.py IN.apk OUT.apk   (OUT is unaligned: run zipalign -p 4)
"""
import os, re, subprocess, sys, tempfile, zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
OWNER = 'Lorg/codeaurora/ims/QtiVideoCallDataUsage;->'
OLD, NEW = OWNER + 'getLteDataUsage()J', OWNER + 'getWwanDataUsage()J'


def jar(name, *args):
    subprocess.run(['java', '-jar', os.path.join(HERE, 'apktool', name), *args], check=True)


def main(src, dst):
    with zipfile.ZipFile(src) as z, tempfile.TemporaryDirectory(prefix='ims') as work:
        patched, hits = {}, 0
        for name in z.namelist():
            if not re.fullmatch(r'classes\d*\.dex', name) or b'getLteDataUsage' not in z.read(name):
                continue
            dex, out = os.path.join(work, name), os.path.join(work, name + '.d')
            with open(dex, 'wb') as f:
                f.write(z.read(name))
            jar('baksmali.jar', 'd', dex, '-o', out)
            for d, _, files in os.walk(out):
                for fn in files:
                    p = os.path.join(d, fn)
                    s = open(p, encoding='utf-8').read()
                    if OLD in s:
                        hits += s.count(OLD)
                        open(p, 'w', encoding='utf-8').write(s.replace(OLD, NEW))
            jar('smali.jar', 'a', out, '-o', dex, '--api', '34')
            patched[name] = open(dex, 'rb').read()
        with zipfile.ZipFile(dst, 'w') as zo:
            for info in z.infolist():
                ni = zipfile.ZipInfo(info.filename, info.date_time)
                ni.compress_type, ni.external_attr = info.compress_type, info.external_attr
                zo.writestr(ni, patched.get(info.filename) or z.read(info.filename))
    print(f'ims.apk: {hits} getLteDataUsage call(s) now use getWwanDataUsage')


if __name__ == '__main__':
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
