#!/usr/bin/env python3
"""Let the camera control bus recover from a fault (SM8350 camera.ko).

A failed transfer on a CCI master sets its status to -EINVAL. cam_cci_core_cfg
then rejects every command but MSM_CCI_RELEASE with "CCI hardware is resetting",
including MSM_CCI_INIT, which is what resets the master and clears the status.
So one chip that stops answering takes its whole bus down until a reboot. On the
9 Pro the main camera's OIS chip shares a bus with the front camera: with a dead
OIS chip, opening the front camera aborts the camera service in
CSLAcquireDeviceHW. This doesn't bring the OIS chip itself back.

Source equivalent, cam_cci_core.c:
    status < 0 && cmd != MSM_CCI_RELEASE  ->  status < 0 && cmd > MSM_CCI_RELEASE
(MSM_CCI_INIT = 0, MSM_CCI_RELEASE = 1). That is one condition code: b.ne -> b.hi.

Usage: patch_camera_cci_recover.py <camera.ko>...
Exit code: 0 all patched (or already patched), 1 some file does not match (left alone).
"""
import struct
import sys

FUNC = b"cam_cci_core_cfg"


def find_func(d):
    if d[:6] != b"\x7fELF\x02\x01" or struct.unpack_from("<H", d, 18)[0] != 183:
        return None
    shoff = struct.unpack_from("<Q", d, 40)[0]
    entsize, num = struct.unpack_from("<HH", d, 58)
    sec = [struct.unpack_from("<IIQQQQIIQQ", d, shoff + i * entsize) for i in range(num)]
    for s in sec:
        if s[1] != 2:  # SHT_SYMTAB
            continue
        strs = sec[s[6]]
        for off in range(s[4], s[4] + s[5], 24):
            name, info, _, shndx, value, size = struct.unpack_from("<IBBHQQ", d, off)
            if info & 15 != 2 or not 0 < shndx < num:
                continue
            start = strs[4] + name
            if d[start:start + len(FUNC) + 1] == FUNC + b"\0":
                return sec[shndx][4] + value, size
    return None


def patch(path):
    with open(path, "rb") as f:
        d = bytearray(f.read())
    func = find_func(d)
    if not func:
        return f"{FUNC.decode()} not found"
    hits = []
    for off in range(func[0], func[0] + func[1] - 8, 4):
        tbz, cmp_, br = struct.unpack_from("<III", d, off)
        if (tbz & 0xFFF80000 == 0x36F80000              # tbz wN, #31, ...
                and tbz >> 5 & 0x3FFF == 3              # ... skipping the next two
                and cmp_ & 0xFFFFFC1F == 0x7100041F     # cmp wM, #1
                and br & 0xFF000010 == 0x54000000 and br & 15 in (1, 8)):
            hits.append((off + 8, br))
    if len(hits) != 1:
        return f"expected 1 check, found {len(hits)}"
    off, br = hits[0]
    if br & 15 == 8:
        print(f"camera cci: already patched {path}")
        return None
    struct.pack_into("<I", d, off, br & ~15 | 8)
    with open(path, "r+b") as f:  # same inode, size and mode
        f.seek(off)
        f.write(d[off:off + 4])
    print(f"camera cci: patched {path} at {off:#x}")
    return None


rc = 0
for p in sys.argv[1:]:
    err = patch(p)
    if err:
        print(f"camera cci: {p}: {err}, left alone")
        rc = 1
sys.exit(rc)
