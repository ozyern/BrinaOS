#!/usr/bin/env python3
"""Rename a DT_NEEDED / DT_SONAME entry in place (names of equal length).

Used to give the Android 17 RIL stack (ril_fix_A17_SM8350.zip, built against
a newer libc++) its own copy of libc++ as /odm/lib64/libcxx.so while every
other vendor process keeps the VNDK v30 libc++.so:

    patch_elf_needed.py libc++.so libcxx.so <elf> [<elf> ...]

Every DT_NEEDED and DT_SONAME equal to OLD is rewritten to NEW, which also
covers the matching verneed entry (it points at the same string).
exit 0 = patched / nothing to do, 1 = bad input (file untouched)
"""
import struct
import sys

DT_NULL, DT_NEEDED, DT_STRTAB, DT_STRSZ, DT_SONAME = 0, 1, 5, 10, 14


def fail(msg):
    print("patch_elf_needed: " + msg, file=sys.stderr)
    sys.exit(1)


def patch(path, old, new):
    d = bytearray(open(path, "rb").read())
    if d[:4] != b"\x7fELF" or d[4] != 2 or d[5] != 1:
        fail("%s: not a little-endian ELF64 file" % path)
    e_phoff, = struct.unpack_from("<Q", d, 0x20)
    e_phentsize, e_phnum = struct.unpack_from("<HH", d, 0x36)
    loads, dynamic = [], None
    for i in range(e_phnum):
        p_type, _, p_offset, p_vaddr, _, p_filesz, _, _ = struct.unpack_from("<IIQQQQQQ", d, e_phoff + i * e_phentsize)
        if p_type == 1:
            loads.append((p_vaddr, p_offset, p_filesz))
        elif p_type == 2:
            dynamic = (p_offset, p_filesz)
    if dynamic is None:
        fail("%s: no PT_DYNAMIC" % path)

    def off(vaddr):
        for v, o, sz in loads:
            if v <= vaddr < v + sz:
                return vaddr - v + o
        fail("%s: address 0x%x not in a PT_LOAD" % (path, vaddr))

    entries = []
    for i in range(dynamic[1] // 16):
        tag, val = struct.unpack_from("<qQ", d, dynamic[0] + i * 16)
        if tag == DT_NULL:
            break
        entries.append((tag, val))
    tags = dict((t, v) for t, v in reversed(entries))
    if DT_STRTAB not in tags or DT_STRSZ not in tags:
        fail("%s: no dynamic string table" % path)
    strtab, strsz = off(tags[DT_STRTAB]), tags[DT_STRSZ]

    changed = 0
    for tag, val in entries:
        if tag not in (DT_NEEDED, DT_SONAME) or val + len(old) >= strsz:
            continue
        o = strtab + val
        if d[o:o + len(old) + 1] == old + b"\0" and (val == 0 or d[o - 1] == 0):
            d[o:o + len(new)] = new
            changed += 1
        elif d[o:o + len(new) + 1] == new + b"\0":
            pass  # already renamed
    if changed:
        open(path, "wb").write(d)
        print("%s: %s -> %s" % (path, old.decode(), new.decode()))


def main(argv):
    if len(argv) < 4:
        fail("usage: patch_elf_needed.py OLD NEW ELF...")
    old, new = argv[1].encode(), argv[2].encode()
    if len(old) != len(new):
        fail("OLD and NEW must be the same length")
    for path in argv[3:]:
        patch(path, old, new)


if __name__ == "__main__":
    main(sys.argv)
