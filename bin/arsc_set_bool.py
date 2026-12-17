#!/usr/bin/env python3
"""Set a <bool> (or <integer>) resource in an APK's resources.arsc in place.

apktool cannot round-trip some Android 16 overlays (flagged resources decode
as "(F)"), so instead of rebuilding, flip the Res_value data of every entry of
type "bool" named NAME, in every configuration. The zip entry is rewritten
stored (uncompressed, 4-byte aligned) like aapt does for resources.arsc; the
APK Signing Block is dropped, put it back with apk_copy_sigblock.py.

usage: arsc_set_bool.py APK NAME true|false|int:N
"""
import struct, sys, zipfile, shutil, os, tempfile

RES_STRING_POOL, RES_TABLE_PACKAGE, RES_TABLE_TYPE = 0x0001, 0x0200, 0x0201
TYPE_INT_BOOLEAN = 0x12
TYPE_INT_DEC = 0x10


def strings(buf, off):
    _, hsize, _ = struct.unpack_from("<HHI", buf, off)
    count, _, flags, sstart, _ = struct.unpack_from("<IIIII", buf, off + 8)
    utf8 = flags & (1 << 8)
    offs = struct.unpack_from(f"<{count}I", buf, off + hsize)
    out = []
    for o in offs:
        p = off + sstart + o
        if utf8:
            n = buf[p]; p += 2 if n & 0x80 else 1          # utf16 length
            n = buf[p]; m = n
            if n & 0x80:
                m = ((n & 0x7F) << 8) | buf[p + 1]; p += 1
            p += 1
            out.append(buf[p:p + m].decode("utf-8", "replace"))
        else:
            n = struct.unpack_from("<H", buf, p)[0]; p += 2
            if n & 0x8000:
                n = ((n & 0x7FFF) << 16) | struct.unpack_from("<H", buf, p)[0]; p += 2
            out.append(buf[p:p + 2 * n].decode("utf-16-le", "replace"))
    return out


def patch(arsc, name, value, rtype="bool", dtype=TYPE_INT_BOOLEAN):
    buf = bytearray(arsc)
    _, hsize, _ = struct.unpack_from("<HHI", buf, 0)
    pos, hits = hsize, 0
    while pos < len(buf):
        ctype, chsize, csize = struct.unpack_from("<HHI", buf, pos)
        if ctype == RES_TABLE_PACKAGE:
            type_off, _, key_off = struct.unpack_from("<III", buf, pos + 268)
            types = strings(buf, pos + type_off)
            keys = strings(buf, pos + key_off)
            if name not in keys:
                pos += csize; continue
            kidx = keys.index(name)
            p = pos + chsize
            while p < pos + csize:
                t, th, ts = struct.unpack_from("<HHI", buf, p)
                if t == RES_TABLE_TYPE and types[buf[p + 8] - 1] == rtype:
                    flags = buf[p + 9]
                    count, estart = struct.unpack_from("<II", buf, p + 12)
                    for i in range(count):
                        if flags & 0x01:      # sparse: (idx u16, offset/4 u16)
                            eo = struct.unpack_from("<H", buf, p + th + 4 * i + 2)[0] * 4
                        elif flags & 0x02:    # offset16: offset/4, 0xffff = none
                            eo = struct.unpack_from("<H", buf, p + th + 2 * i)[0]
                            if eo == 0xFFFF: continue
                            eo *= 4
                        else:
                            eo = struct.unpack_from("<I", buf, p + th + 4 * i)[0]
                            if eo == 0xFFFFFFFF: continue
                        e = p + estart + eo
                        esize, eflags = struct.unpack_from("<HH", buf, e)
                        if eflags & 0x08:     # compact: size=key, flags>>8=type, key field=data
                            if esize == kidx and (eflags >> 8) == dtype:
                                struct.pack_into("<I", buf, e + 4, value); hits += 1
                        elif not eflags & 0x01:
                            if struct.unpack_from("<I", buf, e + 4)[0] == kidx and buf[e + esize + 3] == dtype:
                                struct.pack_into("<I", buf, e + esize + 4, value); hits += 1
                p += ts
        pos += csize
    return bytes(buf), hits


apk, name, val = sys.argv[1], sys.argv[2], sys.argv[3]
if val.startswith("int:"):
    rtype, dtype, value = "integer", TYPE_INT_DEC, int(val[4:]) & 0xFFFFFFFF
else:
    rtype, dtype, value = "bool", TYPE_INT_BOOLEAN, 0xFFFFFFFF if val == "true" else 0
with zipfile.ZipFile(apk) as z:
    new, hits = patch(z.read("resources.arsc"), name, value, rtype, dtype)
    if not hits:
        sys.exit(f"{name}: no {rtype} entry found in {apk}")
    fd, tmp = tempfile.mkstemp(dir=os.path.dirname(os.path.abspath(apk))); os.close(fd)
    with zipfile.ZipFile(tmp, "w") as out:
        for info in z.infolist():
            data = new if info.filename == "resources.arsc" else z.read(info.filename)
            ni = zipfile.ZipInfo(info.filename, info.date_time)
            ni.compress_type = zipfile.ZIP_STORED if info.filename == "resources.arsc" else info.compress_type
            ni.external_attr = info.external_attr
            if ni.compress_type == zipfile.ZIP_STORED:
                # pad the local header extra field so the data is 4-byte aligned
                hdr = 30 + len(ni.filename.encode())
                pad = (4 - (out.fp.tell() + hdr) % 4) % 4
                ni.extra = b"\0" * pad
            out.writestr(ni, data)
shutil.move(tmp, apk)
print(f"{name} = {val} in {hits} configuration(s)")
