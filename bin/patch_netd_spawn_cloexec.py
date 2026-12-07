#!/usr/bin/env python3
"""Make netd start dnsmasq on kernels without close_range (hotspot fix).

netd starts dnsmasq (the hotspot's DNS forwarder) with posix_spawn and
POSIX_SPAWN_USEVFORK | POSIX_SPAWN_CLOEXEC_DEFAULT. The Android 17 bionic
handles CLOEXEC_DEFAULT with close_range(CLOSE_RANGE_CLOEXEC) and has no
/proc/self/fd fallback anymore. close_range only exists on Linux 5.9+
(CLOSE_RANGE_CLOEXEC on 5.11+), so on the 4.19/5.4 kernels of SM8250/SM8350
the spawned child dies with exit code 127 before it reaches exec.
netd then logs "Failed to send update command to dnsmasq (Broken pipe)",
Tethering fails setDnsForwarders and turns the hotspot off ~1.5 s after it
comes up.

The flags immediate in the single posix_spawnattr_setflags call is changed
from 0x140 to 0x40 (CLOEXEC_DEFAULT dropped). dnsmasq closes any inherited
descriptors itself at start-up ("Closing inherited file descriptor N").

usage: patch_netd_spawn_cloexec.py <netd>
exit 0 = patched or already patched, 1 = unexpected layout (file untouched),
2 = this netd does not call posix_spawnattr_setflags (nothing to do)
"""
import struct
import sys

POSIX_SPAWN_CLOEXEC_DEFAULT = 0x100
SYMBOL = b"posix_spawnattr_setflags"
R_AARCH64_JUMP_SLOT = 1026


def fail(msg, code=1):
    print("patch_netd_spawn_cloexec: " + msg, file=sys.stderr)
    sys.exit(code)


def sign_extend(value, bits):
    return value - (1 << bits) if value & (1 << (bits - 1)) else value


def main(path):
    d = bytearray(open(path, "rb").read())
    if d[:4] != b"\x7fELF" or d[4] != 2 or d[5] != 1:
        fail("not a little-endian ELF64 file")
    if struct.unpack_from("<H", d, 0x12)[0] != 183:
        fail("not an AArch64 binary")

    e_shoff, = struct.unpack_from("<Q", d, 0x28)
    e_shentsize, e_shnum, e_shstrndx = struct.unpack_from("<HHH", d, 0x3a)
    raw = [struct.unpack_from("<IIQQQQIIQQ", d, e_shoff + i * e_shentsize) for i in range(e_shnum)]
    shstr = raw[e_shstrndx][4]

    def name(o):
        return bytes(d[shstr + o:d.index(b"\0", shstr + o)]).decode()

    secs = {name(s[0]): s for s in raw}  # sh_name, type, flags, addr, offset, size, link, info, align, entsize
    for need in (".plt", ".text", ".rela.plt", ".dynsym", ".dynstr"):
        if need not in secs:
            fail("missing section " + need)

    dynsym, dynstr = secs[".dynsym"][4], secs[".dynstr"][4]

    def sym_name(index):
        st_name, = struct.unpack_from("<I", d, dynsym + index * 24)
        return bytes(d[dynstr + st_name:d.index(b"\0", dynstr + st_name)])

    got = None
    rela = secs[".rela.plt"]
    for i in range(rela[5] // 24):
        r_offset, r_info, _ = struct.unpack_from("<QQq", d, rela[4] + i * 24)
        if r_info & 0xffffffff == R_AARCH64_JUMP_SLOT and sym_name(r_info >> 32) == SYMBOL:
            got = r_offset
    if got is None:
        fail("no %s import" % SYMBOL.decode(), 2)

    def word(sec, va):
        return struct.unpack_from("<I", d, va - sec[3] + sec[4])[0]

    # PLT stub: adrp x16, page ; ldr x17, [x16, #lo12] ; add x16, ... ; br x17
    plt = secs[".plt"]
    stub = None
    for va in range(plt[3], plt[3] + plt[5] - 4, 4):
        i0, i1 = word(plt, va), word(plt, va + 4)
        if (i0 & 0x9f00001f) == 0x90000010 and (i1 & 0xffc003ff) == 0xf9400211:
            imm = sign_extend((((i0 >> 5) & 0x7ffff) << 2) | ((i0 >> 29) & 3), 21)
            if (va & ~0xfff) + (imm << 12) + ((i1 >> 10) & 0xfff) * 8 == got:
                stub = va
                break
    if stub is None:
        fail("PLT stub for %s not found" % SYMBOL.decode())

    text = secs[".text"]
    sites = []
    for va in range(text[3], text[3] + text[5], 4):
        ins = word(text, va)
        if (ins & 0xfc000000) == 0x94000000 and va + sign_extend(ins & 0x3ffffff, 26) * 4 == stub:
            # flags are the 2nd argument: look back for movz w1, #imm16
            for back in range(1, 9):
                mov_va = va - 4 * back
                prev = word(text, mov_va)
                if (prev & 0xffe0001f) == 0x52800001:
                    sites.append((mov_va, prev))
                    break
            else:
                fail("call at 0x%x: flags are not a movz w1 immediate" % va)
    if not sites:
        fail("no call to %s" % SYMBOL.decode(), 2)

    changed = 0
    for mov_va, prev in sites:
        flags = (prev >> 5) & 0xffff
        if flags & POSIX_SPAWN_CLOEXEC_DEFAULT:
            new_flags = flags & ~POSIX_SPAWN_CLOEXEC_DEFAULT
            struct.pack_into("<I", d, mov_va - text[3] + text[4], (prev & ~(0xffff << 5)) | (new_flags << 5))
            print("netd: posix_spawn flags 0x%x -> 0x%x at 0x%x" % (flags, new_flags, mov_va))
            changed += 1
    if changed:
        open(path, "wb").write(d)
    else:
        print("netd: CLOEXEC_DEFAULT already cleared")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        fail("usage: patch_netd_spawn_cloexec.py <netd>")
    main(sys.argv[1])
