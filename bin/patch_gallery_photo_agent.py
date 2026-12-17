#!/usr/bin/env python3
"""Show Photo Agent (AI retouch) in the ColorOS 17 Gallery editor on ported devices.

feature_is_support_ai_retouch is computed by a lambda that builds a
FeatureGetter from two conditions: the app feature
os.graphic.gallery.photoeditor.ai_retoucher (absent = supported) and a
"basic condition" object whose check()Z is a device whitelist (product
series, model blocklist, region, OS version). Ported devices fail the
whitelist, so the editor never offers Photo Agent. Make that check() return
true; the app feature switch still applies.

The basic-condition class is found from the lambda: the first new-instance
after the app-feature getter's <init>(Context, String, Z) that follows the
const-string of the feature name.

usage: patch_gallery_photo_agent.py IN.apk OUT.apk
Writes an unaligned APK (run zipalign -p 4) with the same entries.
Exits 1 unless the anchor and the check() method are found exactly once;
exits 2 (OUT not written) when the Gallery has no Photo Agent at all.
"""
import os
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
BAKSMALI = os.path.join(HERE, 'apktool', 'baksmali.jar')
SMALI = os.path.join(HERE, 'apktool', 'smali.jar')
FEATURE = 'os.graphic.gallery.photoeditor.ai_retoucher'
SKIP = r'(?:[ \t]*\.line \d+\n|[ \t]*\n)*'
ANCHOR = re.compile(
    r'const-string(?:/jumbo)? (\w+), "' + re.escape(FEATURE) + r'"\n'
    r'(?:(?![ \t]*\.end method)[^\n]*\n){0,6}?'
    r'[ \t]*invoke-direct \{[^}]*\}, L[\w/$]+;-><init>\(Landroid/content/Context;Ljava/lang/String;Z\)V\n' + SKIP +
    r'[ \t]*new-instance \w+, (L[\w/$]+;)\n')
CHECK = re.compile(r'(\.method public final check\(\)Z\n[ \t]*\.registers (\d+)\n)')


def baksmali(z, name, work):
    dex = os.path.join(work, name)
    out = os.path.join(work, name + '.d')
    if not os.path.isdir(out):
        open(dex, 'wb').write(z.read(name))
        subprocess.run(['java', '-jar', BAKSMALI, 'd', dex, '-o', out], check=True)
    return out


def main(src, dst):
    with zipfile.ZipFile(src) as z:
        dexes = sorted((n for n in z.namelist() if re.fullmatch(r'classes\d*\.dex', n)),
                       key=lambda n: int(n[7:-4] or 1))
        raw = {n: z.read(n) for n in dexes}
        work = tempfile.mkdtemp(prefix='galpa')
        try:
            classes = set()
            for name in dexes:
                if FEATURE.encode() not in raw[name]:
                    continue
                out = baksmali(z, name, work)
                for d, _, files in os.walk(out):
                    for fn in files:
                        s = open(os.path.join(d, fn), encoding='utf-8').read()
                        if FEATURE in s:
                            classes.update(m.group(2) for m in ANCHOR.finditer(s))
            if not classes:
                if not any(FEATURE.encode() in r for r in raw.values()):
                    print("gallery: no Photo Agent in this Gallery, left as is")
                    return 2
                print("gallery: Photo Agent condition class not found")
                return 1
            if len(classes) != 1:
                print(f"gallery: expected one Photo Agent condition class, found {sorted(classes)}")
                return 1
            cls = classes.pop()
            rel = cls[1:-1] + '.smali'
            # the class is defined in the dex whose class list has it; try the
            # dexes that mention the descriptor
            for name in dexes:
                if cls.encode() not in raw[name]:
                    continue
                out = baksmali(z, name, work)
                p = os.path.join(out, rel)
                if not os.path.isfile(p):
                    continue
                s = open(p, encoding='utf-8').read()
                s, n = CHECK.subn(lambda m: m.group(1) + '    const/4 v0, 0x1\n    return v0\n', s)
                if n != 1:
                    print(f"gallery: expected one check()Z in {cls}, found {n}")
                    return 1
                open(p, 'w', encoding='utf-8').write(s)
                newdex = os.path.join(work, name + '.new')
                subprocess.run(['java', '-jar', SMALI, 'a', out, '-o', newdex, '--api', '36'], check=True)
                patched = open(newdex, 'rb').read()
                with zipfile.ZipFile(dst, 'w') as zo:
                    for info in z.infolist():
                        ni = zipfile.ZipInfo(info.filename, info.date_time)
                        ni.compress_type = info.compress_type
                        ni.external_attr = info.external_attr
                        zo.writestr(ni, patched if info.filename == name else z.read(info.filename))
                print(f"gallery: Photo Agent device check ({cls} in {name}) now passes")
                return 0
            print(f"gallery: {cls} not defined in any dex")
            return 1
        finally:
            shutil.rmtree(work, ignore_errors=True)


if __name__ == '__main__':
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    sys.exit(main(sys.argv[1], sys.argv[2]))
