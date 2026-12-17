#!/usr/bin/env python3
"""Keep an older com.qualcomm.location from crash-looping on Android 17.

The base ROM's OsAgent.handleSubscribe registers its subscription listener
with SubscriptionManager.addOnSubscriptionsChangedListener(
listener.getHandlerExecutor(), listener). getHandlerExecutor() is a hidden
method Android 17 removed, so the IZatServiceContext thread dies with
NoSuchMethodError on every start, and each death of IzatService throws
DeadObjectException in system_server's IZatManager (soft reboot).

Register through the public one-argument addOnSubscriptionsChangedListener
instead: it runs callbacks on the listener's creator Looper, which is the same
Handler looper the listener was built with.

usage: patch_qcom_location_subscription.py IN.apk OUT.apk
Writes an unaligned APK (run zipalign -p 4) with the same entries. Exits 1 if
the call is not found; exits 0 and copies IN unchanged if it is already gone.
"""
import os
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
BAKSMALI = os.path.join(HERE, 'apktool', 'baksmali.jar')
SMALI = os.path.join(HERE, 'apktool', 'smali.jar')
SKIP = r'(?:[ \t]*\.line \d+\n|[ \t]*\n)*'

CALL = re.compile(
    r'([ \t]*)invoke-virtual \{(\w+)\}, Landroid/telephony/SubscriptionManager\$OnSubscriptionsChangedListener;'
    r'->getHandlerExecutor\(\)Lcom/android/internal/telephony/util/HandlerExecutor;\n' + SKIP +
    r'[ \t]*move-result-object \2\n' + SKIP +
    r'([ \t]*iget-object (\w+), \w+, L[\w/$]+;->[\w$]+:Landroid/telephony/SubscriptionManager\$OnSubscriptionsChangedListener;\n)' + SKIP +
    r'[ \t]*invoke-virtual \{(\w+), \2, \4\}, Landroid/telephony/SubscriptionManager;'
    r'->addOnSubscriptionsChangedListener\(Ljava/util/concurrent/Executor;'
    r'Landroid/telephony/SubscriptionManager\$OnSubscriptionsChangedListener;\)V\n')


def main(src, dst):
    with zipfile.ZipFile(src) as z:
        dexes = [n for n in z.namelist() if re.fullmatch(r'classes\d*\.dex', n)]
        work = tempfile.mkdtemp(prefix='qloc')
        try:
            patched = {}
            for name in dexes:
                with z.open(name) as f:
                    data = f.read()
                if b'getHandlerExecutor' not in data:
                    continue
                dex = os.path.join(work, name)
                out = os.path.join(work, name + '.d')
                open(dex, 'wb').write(data)
                subprocess.run(['java', '-jar', BAKSMALI, 'd', dex, '-o', out], check=True)
                hits = 0
                for d, _, files in os.walk(out):
                    for fn in files:
                        p = os.path.join(d, fn)
                        s = open(p, encoding='utf-8').read()
                        if 'getHandlerExecutor' not in s:
                            continue
                        s, n = CALL.subn(
                            lambda m: m.group(3) + f'{m.group(1)}invoke-virtual {{{m.group(5)}, {m.group(4)}}}, '
                            'Landroid/telephony/SubscriptionManager;->addOnSubscriptionsChangedListener('
                            'Landroid/telephony/SubscriptionManager$OnSubscriptionsChangedListener;)V\n', s)
                        if 'getHandlerExecutor' in s:
                            print(f"unhandled getHandlerExecutor call in {os.path.relpath(p, out)}")
                            return 1
                        if n:
                            open(p, 'w', encoding='utf-8').write(s)
                            hits += n
                if hits:
                    subprocess.run(['java', '-jar', SMALI, 'a', out, '-o', dex, '--api', '30'], check=True)
                    patched[name] = open(dex, 'rb').read()
                    print(f"com.qualcomm.location: {hits} getHandlerExecutor registration(s) in {name} now use the Looper API")
            if not patched:
                print("com.qualcomm.location: no getHandlerExecutor call, left as is")
                shutil.copyfile(src, dst)
                return 0
            with zipfile.ZipFile(dst, 'w') as zo:
                for info in z.infolist():
                    ni = zipfile.ZipInfo(info.filename, info.date_time)
                    ni.compress_type = info.compress_type
                    ni.external_attr = info.external_attr
                    zo.writestr(ni, patched.get(info.filename) or z.read(info.filename))
            return 0
        finally:
            shutil.rmtree(work, ignore_errors=True)


if __name__ == '__main__':
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    sys.exit(main(sys.argv[1], sys.argv[2]))
