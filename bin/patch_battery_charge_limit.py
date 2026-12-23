#!/usr/bin/env python3
"""Make the charging limit work on kernels without chg_up_limit (SM8250/SM8350).

At the "Custom charging limit" (or the 80% smart charging stop) Battery.apk only
sends setChgConfig(5, "4++...") and the charger HAL writes that to
/sys/class/oplus_chg/common/chg_up_limit. The 4.19/5.4 kernels have no such node,
so charging never stops. They do have mmi_charging_enable (stop charging the
battery, keep running from the cable), reachable via setPsyMmiChgEn.

This adds a helper class to the decoded Battery.apk and calls it from the method
that sends "4++". Unlike chg_up_limit, mmi_charging_enable has no level logic, so
the helper stops at the limit and resumes 2% below it. Resuming is delayed 5 s:
stopping a SUPERVOOC charge can look like a short unplug, and resuming on that
would switch charging on and off in a loop. If the kernel has chg_up_limit the
helper does nothing.

feather/stock 5.4 keep the stop across an unplug (charging_suspend) and refuse to
re-enable charging while a stop voter is active, so the helper also resumes after
an unplug and on app start, and repeats the resume until the battery charges.

Usage: patch_battery_charge_limit.py <decoded Battery dir>
Exit code: 0 patched (or already patched), 1 hook point not found.
"""
import re
import sys
from pathlib import Path

CLS = "Lcom/brina/battery/ChargeLimit;"
SMALI = r'''.class public final Lcom/brina/battery/ChargeLimit;
.super Landroid/content/BroadcastReceiver;
.implements Ljava/lang/Runnable;

.field private static sInstance:Lcom/brina/battery/ChargeLimit;

# limits in %, 0 = not active
.field private smart:I
.field private regular:I
.field private level:I
.field private plugged:I
# what was last written to mmi_charging_enable
.field private enabled:Z
# level at the last stop; charging past it means the kernel re-enabled itself
.field private stopLevel:I
# resumed, but not seen charging yet: the kernel refuses to re-enable charging
# while a stop voter (battery too hot/cold) is active, so keep asking
.field private confirm:Z
.field private final handler:Landroid/os/Handler;

.method private constructor <init>()V
    .registers 3
    invoke-direct {p0}, Landroid/content/BroadcastReceiver;-><init>()V
    const/4 v0, 0x1
    iput-boolean v0, p0, Lcom/brina/battery/ChargeLimit;->enabled:Z
    new-instance v0, Landroid/os/Handler;
    invoke-static {}, Landroid/os/Looper;->getMainLooper()Landroid/os/Looper;
    move-result-object v1
    invoke-direct {v0, v1}, Landroid/os/Handler;-><init>(Landroid/os/Looper;)V
    iput-object v0, p0, Lcom/brina/battery/ChargeLimit;->handler:Landroid/os/Handler;
    return-void
.end method

# type: 1 = custom limit, else the 80% smart charging stop. on: 1 = stop charging
.method public static declared-synchronized set(IILandroid/content/Context;)V
    .registers 8
    const-class v4, Lcom/brina/battery/ChargeLimit;
    monitor-enter v4
    :try_start
    new-instance v0, Ljava/io/File;
    const-string v1, "/sys/class/oplus_chg/common/chg_up_limit"
    invoke-direct {v0, v1}, Ljava/io/File;-><init>(Ljava/lang/String;)V
    invoke-virtual {v0}, Ljava/io/File;->exists()Z
    move-result v0
    if-nez v0, :done

    sget-object v0, Lcom/brina/battery/ChargeLimit;->sInstance:Lcom/brina/battery/ChargeLimit;
    if-nez v0, :have
    # nothing to release if charging was never stopped
    if-eqz p1, :done
    new-instance v0, Lcom/brina/battery/ChargeLimit;
    invoke-direct {v0}, Lcom/brina/battery/ChargeLimit;-><init>()V
    sput-object v0, Lcom/brina/battery/ChargeLimit;->sInstance:Lcom/brina/battery/ChargeLimit;
    :have
    const/4 v1, 0x0
    if-eqz p1, :store
    const/16 v1, 0x50
    const/4 v2, 0x1
    if-ne p0, v2, :store
    invoke-virtual {p2}, Landroid/content/Context;->getContentResolver()Landroid/content/ContentResolver;
    move-result-object v2
    const-string v3, "regular_charge_protection_open_power_level"
    invoke-static {v2, v3, v1}, Landroid/provider/Settings$System;->getInt(Landroid/content/ContentResolver;Ljava/lang/String;I)I
    move-result v1
    :store
    const/4 v2, 0x1
    if-ne p0, v2, :store_smart
    iput v1, v0, Lcom/brina/battery/ChargeLimit;->regular:I
    goto :register
    :store_smart
    iput v1, v0, Lcom/brina/battery/ChargeLimit;->smart:I
    :register
    # re-registering returns the sticky battery state; drop the old one first
    invoke-virtual {p2}, Landroid/content/Context;->getApplicationContext()Landroid/content/Context;
    move-result-object v1
    if-nez v1, :have_ctx
    move-object v1, p2
    :have_ctx
    :try_unreg
    invoke-virtual {v1, v0}, Landroid/content/Context;->unregisterReceiver(Landroid/content/BroadcastReceiver;)V
    :try_unreg_end
    .catch Ljava/lang/IllegalArgumentException; {:try_unreg .. :try_unreg_end} :not_registered
    :after_unreg
    new-instance v2, Landroid/content/IntentFilter;
    const-string v3, "android.intent.action.BATTERY_CHANGED"
    invoke-direct {v2, v3}, Landroid/content/IntentFilter;-><init>(Ljava/lang/String;)V
    invoke-virtual {v1, v0, v2}, Landroid/content/Context;->registerReceiver(Landroid/content/BroadcastReceiver;Landroid/content/IntentFilter;)Landroid/content/Intent;
    move-result-object v2
    invoke-virtual {v0, v1, v2}, Lcom/brina/battery/ChargeLimit;->onReceive(Landroid/content/Context;Landroid/content/Intent;)V
    :try_end
    .catch Ljava/lang/Throwable; {:try_start .. :try_end} :failed
    :done
    monitor-exit v4
    return-void

    :not_registered
    move-exception v2
    goto :after_unreg

    :failed
    move-exception v0
    const-string v1, "BrinaChargeLimit"
    const-string v2, "set failed"
    invoke-static {v1, v2, v0}, Landroid/util/Log;->e(Ljava/lang/String;Ljava/lang/String;Ljava/lang/Throwable;)I
    goto :done
.end method

# Called when the app's charge protection controller is created: if the app died
# while charging was stopped, nothing else would switch it back on.
.method public static reset()V
    .registers 2
    :try_start
    invoke-static {}, Landroid/app/Application;->getProcessName()Ljava/lang/String;
    move-result-object v0
    const-string v1, ":"
    invoke-virtual {v0, v1}, Ljava/lang/String;->contains(Ljava/lang/CharSequence;)Z
    move-result v0
    if-nez v0, :done
    sget-object v0, Lcom/brina/battery/ChargeLimit;->sInstance:Lcom/brina/battery/ChargeLimit;
    if-nez v0, :done
    new-instance v0, Ljava/io/File;
    const-string v1, "/sys/class/oplus_chg/common/chg_up_limit"
    invoke-direct {v0, v1}, Ljava/io/File;-><init>(Ljava/lang/String;)V
    invoke-virtual {v0}, Ljava/io/File;->exists()Z
    move-result v0
    if-nez v0, :done
    new-instance v0, Lcom/brina/battery/ChargeLimit;
    invoke-direct {v0}, Lcom/brina/battery/ChargeLimit;-><init>()V
    sput-object v0, Lcom/brina/battery/ChargeLimit;->sInstance:Lcom/brina/battery/ChargeLimit;
    iget-object v1, v0, Lcom/brina/battery/ChargeLimit;->handler:Landroid/os/Handler;
    invoke-virtual {v1, v0}, Landroid/os/Handler;->post(Ljava/lang/Runnable;)Z
    :try_end
    .catch Ljava/lang/Throwable; {:try_start .. :try_end} :failed
    :done
    return-void
    :failed
    move-exception v0
    goto :done
.end method

.method public declared-synchronized onReceive(Landroid/content/Context;Landroid/content/Intent;)V
    .registers 6
    monitor-enter p0
    if-eqz p2, :eval
    const-string v0, "level"
    const/4 v1, 0x0
    invoke-virtual {p2, v0, v1}, Landroid/content/Intent;->getIntExtra(Ljava/lang/String;I)I
    move-result v0
    iput v0, p0, Lcom/brina/battery/ChargeLimit;->level:I
    const-string v0, "plugged"
    invoke-virtual {p2, v0, v1}, Landroid/content/Intent;->getIntExtra(Ljava/lang/String;I)I
    move-result v0
    iput v0, p0, Lcom/brina/battery/ChargeLimit;->plugged:I
    const-string v0, "status"
    invoke-virtual {p2, v0, v1}, Landroid/content/Intent;->getIntExtra(Ljava/lang/String;I)I
    move-result v0
    const/4 v2, 0x2
    if-eq v0, v2, :charging
    const/4 v2, 0x5
    if-ne v0, v2, :eval
    :charging
    iput-boolean v1, p0, Lcom/brina/battery/ChargeLimit;->confirm:Z
    :eval
    invoke-direct {p0}, Lcom/brina/battery/ChargeLimit;->evaluate()V
    monitor-exit p0
    return-void
.end method

.method private evaluate()V
    .registers 6
    # v0 = lowest active limit
    iget v0, p0, Lcom/brina/battery/ChargeLimit;->smart:I
    iget v1, p0, Lcom/brina/battery/ChargeLimit;->regular:I
    if-lez v1, :got
    if-lez v0, :use_regular
    if-ge v1, v0, :got
    :use_regular
    move v0, v1
    :got
    if-lez v0, :resume
    iget v1, p0, Lcom/brina/battery/ChargeLimit;->plugged:I
    if-eqz v1, :resume
    iget v1, p0, Lcom/brina/battery/ChargeLimit;->level:I
    if-lt v1, v0, :below
    # at or above the limit: stop now, drop a pending resume
    iget-object v2, p0, Lcom/brina/battery/ChargeLimit;->handler:Landroid/os/Handler;
    invoke-virtual {v2, p0}, Landroid/os/Handler;->removeCallbacks(Ljava/lang/Runnable;)V
    iget-boolean v2, p0, Lcom/brina/battery/ChargeLimit;->enabled:Z
    if-nez v2, :stop
    # already stopped, but a quick replug resets mmi_charging_enable to 1
    iget v2, p0, Lcom/brina/battery/ChargeLimit;->stopLevel:I
    if-le v1, v2, :end
    :stop
    iput v1, p0, Lcom/brina/battery/ChargeLimit;->stopLevel:I
    const/4 v2, 0x0
    invoke-direct {p0, v2}, Lcom/brina/battery/ChargeLimit;->write(Z)V
    return-void
    :below
    add-int/lit8 v0, v0, -0x2
    if-le v1, v0, :resume
    # between resume point and limit: keep the current state
    iget-object v2, p0, Lcom/brina/battery/ChargeLimit;->handler:Landroid/os/Handler;
    invoke-virtual {v2, p0}, Landroid/os/Handler;->removeCallbacks(Ljava/lang/Runnable;)V
    return-void
    :resume
    iget-boolean v2, p0, Lcom/brina/battery/ChargeLimit;->enabled:Z
    if-eqz v2, :post
    iget-boolean v2, p0, Lcom/brina/battery/ChargeLimit;->confirm:Z
    if-eqz v2, :end
    iget v2, p0, Lcom/brina/battery/ChargeLimit;->plugged:I
    if-eqz v2, :end
    :post
    iget-object v2, p0, Lcom/brina/battery/ChargeLimit;->handler:Landroid/os/Handler;
    invoke-virtual {v2, p0}, Landroid/os/Handler;->hasCallbacks(Ljava/lang/Runnable;)Z
    move-result v3
    if-nez v3, :end
    const-wide/16 v3, 0x1388
    invoke-virtual {v2, p0, v3, v4}, Landroid/os/Handler;->postDelayed(Ljava/lang/Runnable;J)Z
    :end
    return-void
.end method

.method public declared-synchronized run()V
    .registers 2
    monitor-enter p0
    const/4 v0, 0x1
    invoke-direct {p0, v0}, Lcom/brina/battery/ChargeLimit;->write(Z)V
    monitor-exit p0
    return-void
.end method

.method private write(Z)V
    .registers 6
    iput-boolean p1, p0, Lcom/brina/battery/ChargeLimit;->enabled:Z
    iput-boolean p1, p0, Lcom/brina/battery/ChargeLimit;->confirm:Z
    :try_start
    new-instance v0, Landroid/os/OplusBatteryManager;
    invoke-direct {v0}, Landroid/os/OplusBatteryManager;-><init>()V
    if-eqz p1, :off
    const-string v1, "1"
    goto :send
    :off
    const-string v1, "0"
    :send
    invoke-virtual {v0, v1}, Landroid/os/OplusBatteryManager;->setPsyMmiChgEn(Ljava/lang/String;)V
    new-instance v2, Ljava/lang/StringBuilder;
    const-string v3, "mmi_charging_enable="
    invoke-direct {v2, v3}, Ljava/lang/StringBuilder;-><init>(Ljava/lang/String;)V
    invoke-virtual {v2, v1}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;
    const-string v3, " level="
    invoke-virtual {v2, v3}, Ljava/lang/StringBuilder;->append(Ljava/lang/String;)Ljava/lang/StringBuilder;
    iget v3, p0, Lcom/brina/battery/ChargeLimit;->level:I
    invoke-virtual {v2, v3}, Ljava/lang/StringBuilder;->append(I)Ljava/lang/StringBuilder;
    invoke-virtual {v2}, Ljava/lang/StringBuilder;->toString()Ljava/lang/String;
    move-result-object v2
    const-string v3, "BrinaChargeLimit"
    invoke-static {v3, v2}, Landroid/util/Log;->i(Ljava/lang/String;Ljava/lang/String;)I
    :try_end
    .catch Ljava/lang/Throwable; {:try_start .. :try_end} :failed
    return-void
    :failed
    move-exception v0
    const-string v1, "BrinaChargeLimit"
    const-string v2, "write failed"
    invoke-static {v1, v2, v0}, Landroid/util/Log;->e(Ljava/lang/String;Ljava/lang/String;Ljava/lang/Throwable;)I
    return-void
.end method
'''

# static void x(int type, int on, Context): builds "4++<on>+<limit>+..."
HOOK = re.compile(r'(\.method [^\n]*\bstatic [^\n]*\(IILandroid/content/Context;\)V\n'
                  r'\s*\.(?:registers|locals) \d+\n)((?:(?!\.end method).)*?"4\+\+")', re.S)
CALL = f"    invoke-static {{p0, p1, p2}}, {CLS}->set(IILandroid/content/Context;)V\n"


def main():
    root = Path(sys.argv[1])
    hits = []
    for f in root.rglob("*.smali"):
        text = f.read_text(encoding="utf-8")
        if '"4++"' in text and HOOK.search(text):
            hits.append((f, text))
    if len(hits) != 1:
        print(f"charge limit: expected 1 hook point, found {len(hits)}")
        return 1
    f, text = hits[0]
    if CLS not in text:
        text, n = HOOK.subn(lambda m: m.group(1) + CALL + m.group(2), text)
        if n != 1:
            print(f"charge limit: expected 1 method in {f.name}, found {n}")
            return 1
        f.write_text(text, encoding="utf-8")
    # controller constructor: the class that logs "handleStopCharging"
    for f2 in root.rglob("*.smali"):
        t2 = f2.read_text(encoding="utf-8")
        if '"handleStopCharging: isStopCharging = "' not in t2:
            continue
        ctor = re.search(r'\.method [^\n]*constructor <init>\(Landroid/content/Context;\)V\n.*?\.end method', t2, re.S)
        if ctor and "->reset()V" not in ctor.group(0) and "    return-void\n" in ctor.group(0):
            head, _, tail = ctor.group(0).rpartition("    return-void\n")
            body = head + f"    invoke-static {{}}, {CLS}->reset()V\n\n    return-void\n" + tail
            f2.write_text(t2[:ctor.start()] + body + t2[ctor.end():], encoding="utf-8")
            print(f"charge limit: reset on start in {f2.relative_to(root)}")
        break
    else:
        print("charge limit: controller not found, no reset on app start")
    # same dex as the caller
    cls_line = re.search(r'^\.class [^\n]*L([^;\s]+);', text, re.M).group(1)
    dex_root = f.parents[cls_line.count("/")]
    out = dex_root / "com/brina/battery/ChargeLimit.smali"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(SMALI, encoding="utf-8")
    print(f"charge limit: hooked {f.relative_to(root)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
