#!/usr/bin/env python3
"""Add the OnePlus 16 "Classic" live wallpapers (Pokemon_1..3.mp4) to an OPPO
port next to the port's own default live wallpapers.

The OPPO WallpaperChooser already contains the
...service.video.op.Pokemon{1,2,3}VideoWallpaper classes and enables each one
whose video file exists. Only its manifest (built per brand) leaves the
services out, and Wallpapers & style only pairs a video with its still from
mix_wallpaper_config.json.

    add_classic_live_wallpapers.py manifest <decoded WallpaperChooser dir>
    add_classic_live_wallpapers.py config   <mix_wallpaper_config.json>
    add_classic_live_wallpapers.py info     <decouping_wallpaper/wallpaper_info.xml>

Wallpapers & style lists stills only from wallpaper_file_name_array in
wallpaper_info.xml (WallpaperFileUtils), and caches that list by versionCode,
so the stills are added there and versionCode is raised.

Thumbnails in the system live picker come from drawable/wallpaper_thumbnial_N
(set per device by an overlay). The port's overlay fills slots 1-2, so these
use slots 3-5, which BrinaClassicLiveWallpaperOverlay.apk provides.

Exit 0 on success (also when already applied), 1 when the input is not
recognised, 2 on bad usage.
"""
import glob
import json
import os
import re
import sys

COMMON = "/my_product/decouping_wallpaper/common"
WALLPAPERS = [
    # (index, video, still, thumbnail slot)
    (1, "Pokemon_1.mp4", "op16_classic_1.webp", 3),
    (2, "Pokemon_2.mp4", "op16_classic_2.webp", 4),
    (3, "Pokemon_3.mp4", "op16_classic_3.webp", 5),
]
SERVICE = "com.android.wallpaper.livepicker.service.video.op.Pokemon{}VideoWallpaper"


def find_info_xml(root, slot):
    """Name of a res/xml wallpaper-info whose thumbnail is slot N."""
    want = f'android:thumbnail="@drawable/wallpaper_thumbnial_{slot}"'
    for path in sorted(glob.glob(os.path.join(root, "resources", "**", "res", "xml", "*.xml"),
                             recursive=True)):
        with open(path, encoding="utf-8") as f:
            text = f.read()
        if "<wallpaper" in text and want in text:
            return os.path.splitext(os.path.basename(path))[0]
    return None


def patch_manifest(root):
    path = os.path.join(root, "AndroidManifest.xml")
    if not os.path.isfile(path):
        print(f"{path}: not found", file=sys.stderr)
        return 1
    with open(path, encoding="utf-8") as f:
        text = f.read()
    if "VideoWallpaperService" not in text and "VideoWallpaper" not in text:
        print("not a WallpaperChooser manifest", file=sys.stderr)
        return 1
    blocks = []
    for idx, video, still, slot in WALLPAPERS:
        name = SERVICE.format(idx)
        if f'android:name="{name}"' in text:
            continue
        info = find_info_xml(root, slot)
        if not info:
            print(f"no wallpaper-info xml for thumbnail slot {slot}", file=sys.stderr)
            return 1
        blocks.append(f'''    <service android:label="Pokemon{idx}"
             android:name="{name}"
             android:permission="android.permission.BIND_WALLPAPER"
             android:exported="true"
             android:process=":wallpaperService">
      <intent-filter>
        <action android:name="android.service.wallpaper.WallpaperService" />
      </intent-filter>
      <meta-data android:name="video_file"
                 android:value="{video}" />
      <meta-data android:name="android.service.wallpaper"
                 android:resource="@xml/{info}" />
      <meta-data android:name="thumbnail_uri"
                 android:value="{COMMON}/{still}" />
    </service>
''')
    if not blocks:
        print("Classic services already declared")
        return 0
    text, n = re.subn(r"(\n\s*</application>)", "\n" + "".join(blocks).rstrip("\n") + r"\1", text, count=1)
    if n != 1:
        print("no </application> in manifest", file=sys.stderr)
        return 1
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)
    print(f"declared {len(blocks)} Classic live wallpaper service(s)")
    return 0


def patch_config(path):
    if os.path.isfile(path):
        with open(path, encoding="utf-8") as f:
            data = json.load(f)
    else:
        data = {"version": 1, "wallpapers": []}
    entries = data.setdefault("wallpapers", [])
    have = {e.get("liveName") for e in entries}
    added = 0
    for _, video, still, _ in WALLPAPERS:
        if video not in have:
            entries.append({"liveName": video, "staticName": still})
            added += 1
    with open(path, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=2)
        f.write("\n")
    print(f"mix_wallpaper_config.json: added {added}, now {len(entries)} wallpaper(s)")
    return 0


def patch_info(path):
    if not os.path.isfile(path):
        print(f"{path}: not found", file=sys.stderr)
        return 1
    with open(path, encoding="utf-8") as f:
        text = f.read()
    m = re.search(r"(<wallpaper_file_name_array>)(.*?)(\n?[ \t]*</wallpaper_file_name_array>)", text, re.S)
    if not m:
        print("no wallpaper_file_name_array in wallpaper_info.xml", file=sys.stderr)
        return 1
    have = set(re.findall(r"<item>\s*([^<]+?)\s*</item>", m.group(2)))
    indent = re.search(r"\n([ \t]*)<item>", m.group(2))
    indent = indent.group(1) if indent else "        "
    new = [os.path.splitext(still)[0] for _, _, still, _ in WALLPAPERS]
    new = [n for n in new if n not in have]
    if not new:
        print("wallpaper_info.xml: Classic stills already listed")
        return 0
    items = m.group(2) + "".join(f"\n{indent}<item>{n}</item>" for n in new)
    text = text[:m.start()] + m.group(1) + items + m.group(3) + text[m.end():]
    text, n = re.subn(r"<versionCode>(\d+)</versionCode>",
                      lambda v: f"<versionCode>{int(v.group(1)) + 1}</versionCode>", text, count=1)
    if n != 1:
        print("no versionCode in wallpaper_info.xml", file=sys.stderr)
        return 1
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)
    print(f"wallpaper_info.xml: listed {len(new)} Classic still(s), versionCode raised")
    return 0


def main():
    if len(sys.argv) != 3 or sys.argv[1] not in ("manifest", "config", "info"):
        print(__doc__, file=sys.stderr)
        return 2
    if sys.argv[1] == "manifest":
        return patch_manifest(sys.argv[2])
    if sys.argv[1] == "info":
        return patch_info(sys.argv[2])
    return patch_config(sys.argv[2])


if __name__ == "__main__":
    sys.exit(main())
