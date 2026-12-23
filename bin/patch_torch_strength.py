#!/usr/bin/env python3
"""Make the ColorOS torch brightness slider work on the SM8350 camera HAL.

SystemUI only shows the slider if the camera reports more than one torch level,
and moving it only does something if the vendor side can set a level. Neither
is true on the OnePlus 9 / 9 Pro:
  * libcameraservice.so sets the maximum level to 1 for a camera HAL that does
    not report one. Raise that to 4.
  * Oplus' sendextcamcmd service looks for the level functions in
    camera.qcom.so, which lacks them. Point it at libbrinatorch.so
    (devices/common/torch), which sets the torch LEDs' current.
  * The camera provider runs as cameraserver and may not write the LED nodes.
    Give them to it at boot.

Usage: patch_torch_strength.py [--shim PATH] <images dir>
  --shim  where the service finds the library (default /odm/lib64/libbrinatorch.so)
The library itself is copied by brina.sh.
Exit code: 0 patched (or already patched), 1 something does not match. All files
are checked first, so on 1 nothing is changed.
"""
import argparse
import os
import struct
import sys

LEVELS = 4
SERVICE = "odm/lib64/vendor.oplus.hardware.sendextcamcmd-V1-service-impl.so"
FRAMEWORK = "system/system/lib64/libcameraservice.so"
RC = "vendor/etc/init/android.hardware.camera.provider@2.4-service_64.rc"
FUNC = (b"_ZN7android21CameraProviderManager12ProviderInfo11DeviceInfo3"
        b"22fixupTorchStrengthTagsEv\0")
HAL_PATH = b"/vendor/lib64/hw/camera.qcom.so"
RC_TEXT = """
# Torch brightness levels (libbrinatorch.so)
on boot
    chown cameraserver camera /sys/class/leds/led:torch_0/brightness
    chown cameraserver camera /sys/class/leds/led:torch_1/brightness
"""


def find_func(d, wanted):
    """File offset and size of an exported function of a 64-bit ELF."""
    shoff = struct.unpack_from("<Q", d, 40)[0]
    entsize, num = struct.unpack_from("<HH", d, 58)
    sec = [struct.unpack_from("<IIQQQQIIQQ", d, shoff + i * entsize) for i in range(num)]
    for s in sec:
        if s[1] != 11:  # SHT_DYNSYM
            continue
        strs = sec[s[6]][4]
        for off in range(s[4], s[4] + s[5], 24):
            name, _, _, shndx, value, size = struct.unpack_from("<IBBHQQ", d, off)
            if 0 < shndx < num and d.startswith(wanted, strs + name):
                return value - sec[shndx][3] + sec[shndx][4], size
    return None


def patch_framework(d):
    func = find_func(d, FUNC)
    if not func:
        return "fixupTorchStrengthTags not found"
    words = struct.unpack_from(f"<{func[1] // 4}I", d, func[0])
    mov = lambda n: 0x52800008 | n << 5                      # mov w8, #n
    hits = []
    for i in range(len(words) - 8):
        # mov w8, #n ; mov x0, x20 ; str w8, [x29, #0x1c] ; bl ; mov w1, #2 ... movk w1, #5, lsl #16
        if words[i] in (mov(1), mov(LEVELS)) and words[i + 1:i + 3] == (0xAA1403E0, 0xB9001FA8) \
                and words[i + 4] == 0x52800041 and 0x72A000A1 in words[i + 5:i + 9]:
            hits.append(i)
    if len(hits) != 1:
        return "maximum level code differs"
    struct.pack_into("<I", d, func[0] + 4 * hits[0], mov(LEVELS))
    return None


def patch_service(d, shim):
    new = shim.encode()
    if len(new) > len(HAL_PATH):
        return f"library path longer than {len(HAL_PATH)} characters"
    if b"OplusTurnOnTorchWithStrengthLevel\0" not in d:
        return "no torch level support"
    new = new.ljust(len(HAL_PATH), b"\0") + b"\0"
    if d.count(b"\0" + new) == 1:
        return None
    if d.count(b"\0" + HAL_PATH + b"\0") != 1:
        return "camera HAL path not found"
    d[:] = d.replace(b"\0" + HAL_PATH + b"\0", b"\0" + new)
    return None


def patch_rc(d, _=None):
    if b"led:torch_0" not in d:
        if b"user cameraserver" not in d:
            return "provider does not run as cameraserver"
        d += (b"" if d.endswith(b"\n") else b"\n") + RC_TEXT.encode()
    return None


ap = argparse.ArgumentParser()
ap.add_argument("--shim", default="/odm/lib64/libbrinatorch.so")
ap.add_argument("images")
a = ap.parse_args()
out = []
for rel, fn in ((FRAMEWORK, patch_framework),
                (SERVICE, lambda d: patch_service(d, a.shim)), (RC, patch_rc)):
    path = os.path.join(a.images, rel)
    try:
        with open(path, "rb") as f:
            old = f.read()
        data = bytearray(old)
        err = fn(data)
    except (OSError, struct.error, IndexError) as e:
        err = str(e)
    if err:
        print(f"torch strength: {rel}: {err}, nothing changed")
        sys.exit(1)
    if data != old:
        out.append((path, data))
for path, data in out:
    with open(path, "r+b") as f:
        f.write(data)
    print(f"torch strength: patched {path}")
if not out:
    print("torch strength: already patched")
