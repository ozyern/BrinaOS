#!/usr/bin/env python3
"""Show a steady battery health (maximum capacity) in Battery.apk (SM8250/SM8350).

These devices do not have the charger HAL's UI health value, so the app has to
read /sys/class/oplus_chg/battery/battery_soh. The kernel computes that on the
fly as battery_fcc * 100 / design capacity, and the gauge's FCC is an estimate
that moves with temperature, load and learning, so the shown health jumped
around (60 % to 66 % on a OnePlus 9 Pro). The gauge has no health register.
On the OnePlus 8 Pro the node is dead, so the helper computes the value itself.

The helper takes at most one reading per 6 h, only with the battery at 20-40 C,
keeps the last 15 (Settings.Global brina_battery_soh: time,shown,readings...)
and moves the shown value towards their median by at most 1 % per
reading, ignoring differences below 2 %.

Usage: patch_battery_health.py <decoded Battery dir>
Exit code: 0 patched (or already patched), 1 getUIsohValue caller not found.
"""
import re
import sys
from pathlib import Path

CLS = "Lcom/brina/battery/Soh;"
SMALI = r'''.class public final Lcom/brina/battery/Soh;
.super Ljava/lang/Object;

.method private static read(Ljava/lang/String;)I
    .registers 4
    :try_start
    new-instance v0, Ljava/io/BufferedReader;
    new-instance v1, Ljava/io/FileReader;
    invoke-direct {v1, p0}, Ljava/io/FileReader;-><init>(Ljava/lang/String;)V
    invoke-direct {v0, v1}, Ljava/io/BufferedReader;-><init>(Ljava/io/Reader;)V
    invoke-virtual {v0}, Ljava/io/BufferedReader;->readLine()Ljava/lang/String;
    move-result-object v1
    invoke-virtual {v0}, Ljava/io/BufferedReader;->close()V
    invoke-virtual {v1}, Ljava/lang/String;->trim()Ljava/lang/String;
    move-result-object v1
    invoke-static {v1}, Ljava/lang/Integer;->parseInt(Ljava/lang/String;)I
    move-result v0
    :try_end
    .catch Ljava/lang/Exception; {:try_start .. :try_end} :failed
    return v0
    :failed
    move-exception v0
    const/4 v0, -0x1
    return v0
.end method

.method public static declared-synchronized get()I
    .registers 14
    const-class v12, Lcom/brina/battery/Soh;
    monitor-enter v12
    # v0 = current reading, -1 if invalid
    const-string v0, "/sys/class/oplus_chg/battery/battery_soh"
    invoke-static {v0}, Lcom/brina/battery/Soh;->read(Ljava/lang/String;)I
    move-result v0
    if-lez v0, :compute
    const/16 v1, 0x64
    if-le v0, v1, :valid
    # dead battery_soh node (OnePlus 8 Pro): do the kernel's sum here
    :compute
    const-string v0, "/sys/class/oplus_chg/battery/battery_fcc"
    invoke-static {v0}, Lcom/brina/battery/Soh;->read(Ljava/lang/String;)I
    move-result v0
    if-lez v0, :invalid
    const-string v1, "/sys/class/oplus_chg/battery/design_capacity"
    invoke-static {v1}, Lcom/brina/battery/Soh;->read(Ljava/lang/String;)I
    move-result v1
    if-lez v1, :invalid
    mul-int/lit8 v0, v0, 0x64
    div-int/2addr v0, v1
    if-lez v0, :invalid
    const/16 v1, 0x64
    if-le v0, v1, :valid
    # a new battery can measure slightly above its design capacity
    const/16 v2, 0x78
    if-gt v0, v2, :invalid
    move v0, v1
    goto :valid
    :invalid
    const/4 v0, -0x1
    :valid
    :try_start
    invoke-static {}, Landroid/app/ActivityThread;->currentApplication()Landroid/app/Application;
    move-result-object v1
    if-eqz v1, :ret_raw
    invoke-virtual {v1}, Landroid/app/Application;->getContentResolver()Landroid/content/ContentResolver;
    move-result-object v1
    const-string v2, "brina_battery_soh"
    invoke-static {v1, v2}, Landroid/provider/Settings$Global;->getString(Landroid/content/ContentResolver;Ljava/lang/String;)Ljava/lang/String;
    move-result-object v2
    # v3 = stored fields or null, v4 = number of kept readings, v5 = shown value or -1
    const/4 v3, 0x0
    const/4 v4, 0x0
    const/4 v5, -0x1
    if-eqz v2, :parsed
    const-string v6, ","
    invoke-virtual {v2, v6}, Ljava/lang/String;->split(Ljava/lang/String;)[Ljava/lang/String;
    move-result-object v2
    array-length v6, v2
    const/4 v7, 0x3
    if-lt v6, v7, :parsed
    move-object v3, v2
    add-int/lit8 v4, v6, -0x2
    const/4 v6, 0x1
    aget-object v5, v3, v6
    invoke-static {v5}, Ljava/lang/Integer;->parseInt(Ljava/lang/String;)I
    move-result v5
    :parsed
    if-lez v0, :ret_shown
    const-string v6, "/sys/class/oplus_chg/battery/temp"
    invoke-static {v6}, Lcom/brina/battery/Soh;->read(Ljava/lang/String;)I
    move-result v6
    const/16 v7, 0xc8
    if-lt v6, v7, :ret_shown
    const/16 v7, 0x190
    if-gt v6, v7, :ret_shown
    invoke-static {}, Ljava/lang/System;->currentTimeMillis()J
    move-result-wide v6
    const-wide/16 v8, 0x3e8
    div-long/2addr v6, v8
    long-to-int v6, v6
    if-eqz v3, :take
    const/4 v7, 0x0
    aget-object v7, v3, v7
    invoke-static {v7}, Ljava/lang/Integer;->parseInt(Ljava/lang/String;)I
    move-result v7
    sub-int v7, v6, v7
    if-ltz v7, :take
    const/16 v8, 0x5460
    if-lt v7, v8, :ret_shown
    :take
    # v8 = kept readings + the new one
    const/16 v7, 0xe
    if-le v4, v7, :count_ok
    move v4, v7
    :count_ok
    add-int/lit8 v7, v4, 0x1
    new-array v8, v7, [I
    aput v0, v8, v4
    const/4 v9, 0x0
    :copy
    if-ge v9, v4, :copied
    array-length v10, v3
    sub-int/2addr v10, v4
    add-int/2addr v10, v9
    aget-object v10, v3, v10
    invoke-static {v10}, Ljava/lang/Integer;->parseInt(Ljava/lang/String;)I
    move-result v10
    aput v10, v8, v9
    add-int/lit8 v9, v9, 0x1
    goto :copy
    :copied
    new-instance v11, Ljava/lang/StringBuilder;
    invoke-direct {v11}, Ljava/lang/StringBuilder;-><init>()V
    const/4 v9, 0x0
    :join
    if-ge v9, v7, :joined
    const-string v10, ","
    invoke-virtual {v11, v10}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;
    aget v10, v8, v9
    invoke-virtual {v11, v10}, Ljava/lang/StringBuilder;->append(I)Ljava/lang/StringBuilder;
    add-int/lit8 v9, v9, 0x1
    goto :join
    :joined
    # v9 = median
    invoke-static {v8}, Ljava/util/Arrays;->sort([I)V
    div-int/lit8 v9, v7, 0x2
    aget v9, v8, v9
    add-int/lit8 v10, v7, -0x1
    div-int/lit8 v10, v10, 0x2
    aget v10, v8, v10
    add-int/2addr v9, v10
    add-int/lit8 v9, v9, 0x1
    div-int/lit8 v9, v9, 0x2
    if-gtz v5, :step
    move v5, v9
    goto :store
    :step
    # a 1 % difference is noise, leave it
    sub-int/2addr v9, v5
    const/4 v10, 0x2
    if-lt v9, v10, :not_up
    add-int/lit8 v5, v5, 0x1
    goto :store
    :not_up
    const/4 v10, -0x2
    if-gt v9, v10, :store
    add-int/lit8 v5, v5, -0x1
    :store
    new-instance v10, Ljava/lang/StringBuilder;
    invoke-direct {v10}, Ljava/lang/StringBuilder;-><init>()V
    invoke-virtual {v10, v6}, Ljava/lang/StringBuilder;->append(I)Ljava/lang/StringBuilder;
    const-string v9, ","
    invoke-virtual {v10, v9}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;
    invoke-virtual {v10, v5}, Ljava/lang/StringBuilder;->append(I)Ljava/lang/StringBuilder;
    invoke-virtual {v11}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;
    move-result-object v9
    invoke-virtual {v10, v9}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;
    invoke-virtual {v10}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;
    move-result-object v9
    const-string v10, "brina_battery_soh"
    invoke-static {v1, v10, v9}, Landroid/provider/Settings$Global;->putString(Landroid/content/ContentResolver;Ljava/lang/String;Ljava/lang/String;)Z
    :ret_shown
    if-lez v5, :ret_raw
    move v0, v5
    :try_end
    .catch Ljava/lang/Throwable; {:try_start .. :try_end} :failed
    :ret_raw
    monitor-exit v12
    return v0
    :failed
    move-exception v1
    const-string v2, "BrinaSoh"
    const-string v3, "health filter failed"
    invoke-static {v2, v3, v1}, Landroid/util/Log;->e(Ljava/lang/String;Ljava/lang/String;Ljava/lang/Throwable;)I
    goto :ret_raw
.end method
'''

METHOD = re.compile(r'(\.method [^\n]*\)I\n)((?:(?!\.end method).)*?)(\.end method)', re.S)
BODY = f"    .registers 6\n    invoke-static {{}}, {CLS}->get()I\n    move-result v0\n    return v0\n"


def main():
    root = Path(sys.argv[1])
    dex_root = None
    for f in root.rglob("*.smali"):
        text = f.read_text(encoding="utf-8")
        if '"getUIsohValue"' not in text and f"{CLS}->get()I" not in text:
            continue
        new = METHOD.sub(lambda m: m.group(1) + BODY + m.group(3)
                         if '"getUIsohValue"' in m.group(2) else m.group(0), text)
        if f"{CLS}->get()I" not in new:
            continue
        if new != text:
            f.write_text(new, encoding="utf-8")
        print(f"battery health: patched {f.relative_to(root)}")
        name = re.search(r'^\.class [^\n]*L([^;\s]+);', new, re.M).group(1)
        dex_root = dex_root or f.parents[name.count("/")]
    if dex_root is None:
        print("battery health: getUIsohValue caller not found")
        return 1
    out = dex_root / "com/brina/battery/Soh.smali"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(SMALI, encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
