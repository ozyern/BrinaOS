#!/usr/bin/env python3
"""Fix the camera's random crash on opening (libCombineLut.so).

Param_BasicTone_CPU's constructor leaves the pointers at +0xef0, +0xef8 and
+0xf00 unset. When its colour tables can't be loaded, CombineLut_Initialize
cleans up and frees whatever those fields held before, which aborts the app
("Pointer tag for 0x... was truncated") if the memory wasn't already zero.

The constructor has no room for more code, but it stores -1.0f at +0x1264 in two
steps. One wider store does the same (a later store zeroes the excess), and the
two freed instructions clear the three pointers.

Usage: patch_camera_combinelut.py <libCombineLut.so>...
Exit code: 0 all patched (or already patched), 1 some file does not match (left alone).
"""
import struct
import sys

FUNC = b"_ZN19Param_BasicTone_CPUC2Ev\0"
# offset in the constructor: (old, new)
EDITS = {
    0x88: (0x52B7F009, 0x3D83BC00),  # mov w9, #-1.0f          -> str q0, [x0, #0xef0]
    0x98: (0x0F07F602, 0x4F07F602),  # fmov v2.2s, #-1.0       -> fmov v2.4s, #-1.0
    0xA0: (0xB9126C09, 0xF907801F),  # str w9, [x0, #0x126c]   -> str xzr, [x0, #0xf00]
    0xAC: (0xFC286802, 0x3CA86802),  # str d2, [x0, x8]        -> str q2, [x0, x8]
}
# mov w8, #0x1264 and the later str q0, [x0, #0x1270] that the wider store relies on
KEEP = {0x9C: 0x52824C88, 0xC8: 0x3D849C00}


def find_func(d):
    if d[:6] != b"\x7fELF\x02\x01" or struct.unpack_from("<H", d, 18)[0] != 183:
        return None
    shoff = struct.unpack_from("<Q", d, 40)[0]
    entsize, num = struct.unpack_from("<HH", d, 58)
    sec = [struct.unpack_from("<IIQQQQIIQQ", d, shoff + i * entsize) for i in range(num)]
    for s in sec:
        if s[1] != 11:  # SHT_DYNSYM
            continue
        strs = sec[s[6]]
        for off in range(s[4], s[4] + s[5], 24):
            name, _, _, shndx, value, size = struct.unpack_from("<IBBHQQ", d, off)
            start = strs[4] + name
            if 0 < shndx < num and d[start:start + len(FUNC)] == FUNC:
                return value - sec[shndx][3] + sec[shndx][4], size
    return None


def patch(path):
    with open(path, "rb") as f:
        d = bytearray(f.read())
    func = find_func(d)
    if not func:
        return "constructor not found"
    base, size = func
    if size <= max(KEEP):
        return "unexpected constructor size"
    word = lambda o: struct.unpack_from("<I", d, base + o)[0]
    if any(word(o) != w for o, w in KEEP.items()):
        return "constructor differs"
    if all(word(o) == new for o, (_, new) in EDITS.items()):
        print(f"camera lut: already patched {path}")
        return None
    if any(word(o) != old for o, (old, _) in EDITS.items()):
        return "constructor differs"
    with open(path, "r+b") as f:
        for o, (_, new) in EDITS.items():
            f.seek(base + o)
            f.write(struct.pack("<I", new))
    print(f"camera lut: patched {path} at {base:#x}")
    return None


rc = 0
for p in sys.argv[1:]:
    err = patch(p)
    if err:
        print(f"camera lut: {p}: {err}, left alone")
        rc = 1
sys.exit(rc)
