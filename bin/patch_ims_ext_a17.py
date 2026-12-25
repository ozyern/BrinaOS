#!/usr/bin/env python3
"""Make an Android 14 oplus-ims-ext.jar work on Android 17.

Android 17's telephony calls two methods on IImsRil that Android 14's binder
does not have (AbstractMethodError in the IMS process). Add them with the same
bodies as Android 17's own jar: both just return true.

usage: patch_ims_ext_a17.py IN.jar OUT.jar   (OUT is unaligned: run zipalign -p 4)
"""
import os, re, sys, tempfile, zipfile

from patch_ims_a17 import jar

STUB = '.super Landroid/telephony/ims/aidl/IImsRil$Stub;'
METHODS = {'switchToPhysicalIms()Z': 2, 'switchToVirtualIms(I)Z': 3}


def main(src, dst):
    with zipfile.ZipFile(src) as z, tempfile.TemporaryDirectory(prefix='imsext') as work:
        patched, stubs = {}, 0
        for name in z.namelist():
            if not re.fullmatch(r'classes\d*\.dex', name) or b'IImsRil$Stub;' not in z.read(name):
                continue
            dex, out = os.path.join(work, name), os.path.join(work, name + '.d')
            with open(dex, 'wb') as f:
                f.write(z.read(name))
            jar('baksmali.jar', 'd', dex, '-o', out)
            for d, _, files in os.walk(out):
                for fn in files:
                    p = os.path.join(d, fn)
                    s = open(p, encoding='utf-8').read()
                    if STUB not in s:
                        continue
                    stubs += 1
                    for sig, regs in METHODS.items():
                        if f' {sig}\n' not in s:
                            s += (f'\n.method public {sig}\n    .registers {regs}\n\n'
                                  '    const/4 v0, 0x1\n\n    return v0\n.end method\n')
                    open(p, 'w', encoding='utf-8').write(s)
            jar('smali.jar', 'a', out, '-o', dex, '--api', '34')
            patched[name] = open(dex, 'rb').read()
        if not stubs:
            sys.exit(f'{src}: no IImsRil binder found')
        with zipfile.ZipFile(dst, 'w') as zo:
            for info in z.infolist():
                ni = zipfile.ZipInfo(info.filename, info.date_time)
                ni.compress_type, ni.external_attr = info.compress_type, info.external_attr
                zo.writestr(ni, patched.get(info.filename) or z.read(info.filename))
    print(f'oplus-ims-ext.jar: {stubs} IImsRil binder(s) now have the Android 17 methods')


if __name__ == '__main__':
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
