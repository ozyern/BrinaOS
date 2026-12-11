#!/usr/bin/env python3
"""Let OSee (com.coloros.ocrscanner) fall back to a supported capture size.

OSee reads its JPEG sizes from the logical back camera and then asks CameraX
for exactly that size with ResolutionStrategy(size, FALLBACK_RULE_NONE).  On
ports whose default back camera (id 0) is not the logical one, e.g. the
OnePlus 9 Pro (logical id 5 lists 4096x3072, id 0 tops out at 4000x3008),
CameraX throws "No available output size is found" on every bind and the
preview stays black.

This patch changes only that fallback rule, from NONE (0) to
CLOSEST_HIGHER_THEN_LOWER (1), in the method that logs
"[createCaptureResolutionSelector] target=".  Devices that do support the
requested size still get it exactly.  Matching uses the log string and the
ResolutionStrategy(Size, int) constructor shape rather than obfuscated class
names.

usage: patch_osee_capture_fallback.py <smali-dir>
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

MARKER = "[createCaptureResolutionSelector] target="
CTOR_RE = re.compile(
    r"^\s*invoke-direct \{[vp]\d+, [vp]\d+, (?P<reg>[vp]\d+)\}, L[^;]+;-><init>\(Landroid/util/Size;I\)V\s*$"
)
CONST_RE = re.compile(r"^(?P<indent>\s*)const/4 (?P<reg>[vp]\d+), 0x0\s*$")


def patch_method(lines: list[str]) -> int:
    patched = 0
    for index, line in enumerate(lines):
        match = CTOR_RE.match(line)
        if not match:
            continue
        reg = match.group("reg")
        # Walk back over .line/blank lines to the instruction that loads the
        # fallback rule into the constructor's int register.
        back = index - 1
        while back >= 0 and (not lines[back].strip() or lines[back].strip().startswith(".line")):
            back -= 1
        const = CONST_RE.match(lines[back]) if back >= 0 else None
        if const and const.group("reg") == reg:
            # R8 reuses this register after the call (e.g. 0 is also the
            # merged CameraX builder type for ImageAnalysis), so only the
            # constructor may see 1: set it just before, put 0 back after.
            # Rewriting the const in place makes OSee build ImageAnalysis
            # with the ImageCapture builder and crash in onCreate with
            # "Invalid target class configuration".
            indent = const.group("indent")
            lines[index] = f"{indent}const/4 {reg}, 0x1\n{line.rstrip()}\n{indent}const/4 {reg}, 0x0\n"
            patched += 1
    return patched


def patch_file(path: Path) -> int:
    lines = path.read_text(encoding="utf-8").splitlines(keepends=True)
    total = 0
    start = None
    for index, line in enumerate(lines):
        if line.startswith(".method "):
            start = index
        elif line.startswith(".end method") and start is not None:
            method = lines[start : index + 1]
            if any(MARKER in l for l in method):
                count = patch_method(method)
                if count:
                    lines[start : index + 1] = method
                    total += count
            start = None
    if total:
        path.write_text("".join(lines), encoding="utf-8", newline="")
    return total


def main() -> int:
    if len(sys.argv) != 2:
        print(__doc__.strip().splitlines()[-1], file=sys.stderr)
        return 2
    root = Path(sys.argv[1])
    candidates = [p for p in root.rglob("*.smali") if MARKER in p.read_text(encoding="utf-8", errors="ignore")]
    total = 0
    for path in candidates:
        count = patch_file(path)
        if count:
            print(f"----> OSee capture size fallback enabled in {path} ({count})")
        total += count
    if total != 1:
        print(f"----> expected exactly 1 OSee capture selector, patched {total}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
