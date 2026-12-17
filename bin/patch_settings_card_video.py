#!/usr/bin/env python3
"""Let the ColorOS 17 About card show its artwork instead of the wallpaper video.

COS17's About device card (AboutDeviceOtaUpdatePreference) plays the stock
ColorOS live wallpaper video from /my_product/decouping_wallpaper/.../
00_ColorOS15 (ColorOS15006_with_mask.mp4, else ColorOS1506[_land].mp4) and
holds its last frame; only when no video is found does it fall back to the
drawables about_device_top_video_{placeholder,last_frame}_17, which a static
overlay can replace. Point the card at file names that do not exist, so it
always uses the drawables. The wallpaper itself keeps its video.

usage: patch_settings_card_video.py IN.apk OUT.apk
Writes an unaligned APK (run zipalign -p 4, then restore the signing block).
Exits 1 unless every video name is found in AboutDeviceOtaUpdatePreference.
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
NAMES = ('ColorOS15006_with_mask.mp4', 'ColorOS1506_land.mp4', 'ColorOS1506.mp4')
CLASS = 'com/oplus/settings/widget/preference/AboutDeviceOtaUpdatePreference.smali'


def main(src, dst):
    with zipfile.ZipFile(src) as z:
        dexes = [n for n in z.namelist() if re.fullmatch(r'classes\d*\.dex', n)
                 and b'AboutDeviceOtaUpdatePreference' in z.read(n) and NAMES[-1].encode() in z.read(n)]
        if len(dexes) != 1:
            print(f"settings: expected one dex with the About card video, found {dexes}")
            return 1
        name = dexes[0]
        work = tempfile.mkdtemp(prefix='setcard')
        try:
            dex = os.path.join(work, name)
            out = os.path.join(work, 'o')
            open(dex, 'wb').write(z.read(name))
            subprocess.run(['java', '-jar', BAKSMALI, 'd', dex, '-o', out], check=True)
            p = os.path.join(out, CLASS)
            if not os.path.isfile(p):
                print("settings: AboutDeviceOtaUpdatePreference not found")
                return 1
            s = open(p, encoding='utf-8').read()
            for n in NAMES:
                s, c = re.subn(r'(const-string(?:/jumbo)? \w+, ")' + re.escape(n) + '"',
                               lambda m: m.group(1) + 'BrinaOS-' + n + '"', s)
                if c < 1:
                    print(f"settings: {n} not found in the About card")
                    return 1
            open(p, 'w', encoding='utf-8').write(s)
            subprocess.run(['java', '-jar', SMALI, 'a', out, '-o', dex, '--api', '36'], check=True)
            patched = open(dex, 'rb').read()
            with zipfile.ZipFile(dst, 'w') as zo:
                for info in z.infolist():
                    ni = zipfile.ZipInfo(info.filename, info.date_time)
                    ni.compress_type = info.compress_type
                    ni.external_attr = info.external_attr
                    zo.writestr(ni, patched if info.filename == name else z.read(info.filename))
            print(f"settings: About card uses its artwork, not the wallpaper video ({name})")
            return 0
        finally:
            shutil.rmtree(work, ignore_errors=True)


if __name__ == '__main__':
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    sys.exit(main(sys.argv[1], sys.argv[2]))
