#!/usr/bin/env python3
"""Let SystemUI start the default assistant on a ColorOS CN port.

AssistManager.startAssist returns early unless FeatureOption.isExpRegion()
(or the super firewall is closed), so on CN nothing that goes through it
reaches the assistant: the power key's Google route
(PhoneWindowManagerExtImpl.launchAssistGoogleSpeechAssistantAction, used when
oplus.software.speech_assist_for_breeno is absent) and any other
startAssist caller. Make that branch unconditional.

usage: patch_cn_systemui_assist.py <decompiled SystemUI dir>
Exits 1 unless the gate is found exactly once.
"""
import os
import re
import sys

SKIP = r'(?:[ \t]*\.line \d+\n|[ \t]*\n)*'
GATE = re.compile(
    r'(invoke-static \{\}, Lcom/oplusos/systemui/common/feature/FeatureOption;->isExpRegion\(\)Z\n' +
    SKIP + r'[ \t]*move-result (\w+)\n' + SKIP + r'[ \t]*)if-nez \2, (:\w+)\n')


def main(root):
    paths = [os.path.join(d, f) for d, _, fs in os.walk(root) for f in fs
             if os.path.join(d, f).endswith('/com/android/systemui/assist/AssistManager.smali')]
    if len(paths) != 1:
        print(f"systemui: expected one AssistManager.smali, found {len(paths)}")
        return 1
    p = paths[0]
    s = open(p, encoding='utf-8').read()
    s, n = GATE.subn(lambda m: f"{m.group(1)}goto {m.group(3)}\n", s)
    if n != 1:
        print(f"systemui: expected one isExpRegion gate in AssistManager, found {n}")
        return 1
    open(p, 'w', encoding='utf-8').write(s)
    print("systemui: AssistManager.startAssist no longer needs isExpRegion")
    return 0


if __name__ == '__main__':
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    sys.exit(main(sys.argv[1]))
