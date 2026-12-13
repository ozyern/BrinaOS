#!/usr/bin/env python3
"""Rebuild an APK from the stock one, taking only AndroidManifest.xml from a
patched build. Same reason as apk_swap_dex.py: APKEditor resource rebuilds are
not trusted on Android 17, so keep stock resources.arsc/res/dex. Only safe when
the patched manifest refers to resources by the stock IDs (APKEditor keeps
them). Run zipalign -p 4 afterwards.

usage: apk_swap_manifest.py STOCK.apk PATCHED.apk OUT.apk
"""
import sys, zipfile

stock, patched, out = sys.argv[1:4]
with zipfile.ZipFile(stock) as zs, zipfile.ZipFile(patched) as zp, zipfile.ZipFile(out, "w") as zo:
    for info in zs.infolist():
        ni = zipfile.ZipInfo(info.filename, info.date_time)
        ni.compress_type = info.compress_type
        ni.external_attr = info.external_attr
        src = zp if info.filename == "AndroidManifest.xml" else zs
        zo.writestr(ni, src.read(info.filename))
