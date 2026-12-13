#!/usr/bin/env python3
"""Turn on the OnePlus "red 1" clock on a non-OnePlus (OPPO) ColorOS port.

Every piece of the red 1 already ships in OPPO ColorOS 17 (SystemUI,
Wallpapers & style, KeyguardPersonalityClocks, VariUIEngine); each app just
hides it behind its own "is this a OnePlus?" check. The switch itself is
Settings.System "oneplus_red_one_enable", which Wallpapers & style flips.

This patches ONLY the brand checks that guard the red 1, never the brand
helpers themselves: flipping BrandUtils.isOneplus would turn the whole of
SystemUI into the OnePlus flavor.

    patch_red_one.py systemui   <decoded SystemUI dir>
    patch_red_one.py wallpapers <decoded Wallpapers dir>
    patch_red_one.py clocks     <decoded KeyguardPersonalityClocks dir>
    patch_red_one.py aod        <decoded VariUIEngine dir>

Exit 0 when at least one gate was patched, 1 when nothing matched (the caller
keeps the stock APK), 2 on bad usage.
"""
import os
import re
import sys

MOVE_RESULT = re.compile(r"^(\s*)move-result (?P<reg>[vp]\d+)\s*$")
INVOKE_BOOL = re.compile(r"^\s*invoke-\w+ \{[^}]*\}, L[^;]+;->\w+\(\)Z\s*$")


def smali_files(root):
    for dirpath, _, names in os.walk(root):
        for name in names:
            if name.endswith(".smali"):
                yield os.path.join(dirpath, name)


def read(path):
    with open(path, encoding="utf-8") as f:
        return f.read().split("\n")


def write(path, lines):
    with open(path, "w", encoding="utf-8") as f:
        f.write("\n".join(lines))


def const_true(indent, reg):
    return f"{indent}const/4 {reg}, 0x1"


def force_call_true(lines, i):
    """lines[i] is an invoke returning Z; make it a constant true. Returns
    True when the following move-result was found and rewritten."""
    for j in range(i + 1, min(i + 4, len(lines))):
        m = MOVE_RESULT.match(lines[j])
        if m:
            lines[i] = ""
            lines[j] = const_true(m.group(1), m.group("reg"))
            return True
        if lines[j].strip() and not lines[j].strip().startswith(".line"):
            return False
    return False


def significant(line):
    s = line.strip()
    return bool(s) and not s.startswith(".line")


def window(lines, i, n):
    """lines[i] plus the next n-1 real instructions (blank lines and .line
    debug info do not count)."""
    out = []
    for line in lines[i:]:
        if significant(line):
            out.append(line)
            if len(out) >= n:
                break
    return "\n".join(out)


def prev_significant(lines, j):
    for k in range(j - 1, -1, -1):
        if significant(lines[k]):
            return k
    return -1


def patch_systemui(root):
    """Clock.onAttachedToWindow/onDetachedFromWindow only listen for the red 1
    setting when FlavorTwoFeatureOption.isFlavorTwoDevice() (== isOneplus)."""
    gate = "Lcom/oplusos/systemui/common/feature/FlavorTwoFeatureOption;->isFlavorTwoDevice()Z"
    hits = 0
    for path in smali_files(root):
        if not path.endswith("/com/android/systemui/statusbar/policy/Clock.smali"):
            continue
        lines = read(path)
        for i, line in enumerate(lines):
            if gate in line and "RedOneStyleObserver;->getInstance" in window(lines, i, 12):
                if force_call_true(lines, i):
                    hits += 1
        if hits:
            write(path, lines)
    return hits


def patch_wallpapers(root):
    """MoreNewPersonalViewModel drops the "oplus_red_one" entry from Wallpapers
    & style unless its isOPlus lazy is true:
        invoke-direct {p0}, ...->r()Z ; move-result v6 ; if-nez v6, :keep
        ... const-string v7, "oplus_red_one" ... (skip entry)
    Force the bool that is tested right before the key compare."""
    hits = 0
    for path in smali_files(root):
        lines = read(path)
        changed = False
        for i, line in enumerate(lines):
            if not re.match(r'^\s*const-string(/jumbo)? [vp]\d+, "oplus_red_one"\s*$', line):
                continue
            # walk back (within the same basic block) to a bool call whose
            # result is branched on; the item-key read in between is a
            # move-result-object and is skipped
            for j in range(i - 1, max(i - 16, 0), -1):
                s = lines[j].strip()
                if s.startswith(".method") or s.startswith(":"):
                    break
                m = MOVE_RESULT.match(lines[j])
                if not m:
                    continue
                reg = m.group("reg")
                nxt = next((x.strip() for x in lines[j + 1:i]
                            if x.strip() and not x.strip().startswith(".line")), "")
                k = prev_significant(lines, j)
                if (re.match(rf"if-(nez|eqz) {reg},", nxt)
                        and k >= 0 and INVOKE_BOOL.match(lines[k])):
                    lines[k] = ""
                    lines[j] = const_true(m.group(1), reg)
                    changed = True
                    hits += 1
                break
        if changed:
            write(path, lines)
    return hits


def find_brand_field(root):
    """The clocks plugin's obfuscated BrandUtils: the class logging
    "init isOnePlus= ". Its first static bool is set from brand == oneplus."""
    for path in smali_files(root):
        text = "\n".join(read(path))
        if '"init isOnePlus= "' not in text or '"oneplus"' not in text:
            continue
        cls = re.search(r"^\.class [^\n]*?(L[^;\s]+;)", text, re.M)
        after = text.split('"oneplus"', 1)[1]
        put = re.search(r"sput-boolean [vp]\d+, (L[^;]+;->\w+:Z)", after)
        if cls and put and put.group(1).startswith(cls.group(1)):
            return put.group(1)
    return None


def patch_clocks(root):
    """Lockscreen clocks only register the red 1 switch observer and draw the
    red layer when BrandUtils.isOnePlus. Force that read in red 1 code only."""
    field = find_brand_field(root)
    if not field:
        return 0
    sget = re.compile(r"^(\s*)sget-boolean (?P<reg>[vp]\d+), " + re.escape(field) + r"\s*$")
    hits = 0
    for path in smali_files(root):
        lines = read(path)
        changed = False
        method = ""
        for i, line in enumerate(lines):
            if line.startswith(".method"):
                method = line
            m = sget.match(line)
            if not m:
                continue
            red_method = re.search(r"RedOne|OnePlusRed", method)
            red_body = "RedOneSwitchListener" in window(lines, i, 8)
            if red_method or red_body:
                lines[i] = const_true(m.group(1), m.group("reg"))
                changed = True
                hits += 1
        if changed:
            write(path, lines)
    return hits


def patch_aod(root):
    """VariUIEngine TimeView reads oneplus_red_one_enable only when
    ProductFlavorOption.isOnePlusDevice() (or the EXP variant)."""
    gate = re.compile(r"ProductFlavorOption;->isOnePlusDevice\(\)Z")
    hits = 0
    for path in smali_files(root):
        if not path.endswith("/com/oplus/egview/widget/TimeView.smali"):
            continue
        lines = read(path)
        for i, line in enumerate(lines):
            if gate.search(line) and '"oneplus_red_one_enable"' in window(lines, i, 14):
                if force_call_true(lines, i):
                    hits += 1
        if hits:
            write(path, lines)
    return hits


MODES = {
    "systemui": patch_systemui,
    "wallpapers": patch_wallpapers,
    "clocks": patch_clocks,
    "aod": patch_aod,
}


def main():
    if len(sys.argv) != 3 or sys.argv[1] not in MODES or not os.path.isdir(sys.argv[2]):
        print(__doc__, file=sys.stderr)
        return 2
    hits = MODES[sys.argv[1]](sys.argv[2])
    print(f"red 1 [{sys.argv[1]}]: patched {hits} gate(s)")
    return 0 if hits else 1


if __name__ == "__main__":
    sys.exit(main())
