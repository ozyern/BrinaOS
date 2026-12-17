#!/usr/bin/env python3
"""Make Circle to Search start from the gesture bar on a ColorOS CN port.

The CN OplusLauncher has the Circle to Search code but keeps it off, and its
only way to start it (through the default assistant) does nothing on CN. On
an APKEditor-decompiled OplusLauncher this:

  1. drops the CN half of "Circle to Search supported"
     (!CN_VERSION && hasSystemFeature(CONTEXTUAL_SEARCH)); the setting
     circle_to_search_enable_navi defaults to it, and on CN the long press
     went to Breeno, which a port does not ship.
  2. drops the same CN check and the hidden gesture bar condition
     (gesture_side_hide_bar_prevention_enable) from
     OplusHideNavHandleController.isSupportCircleToSearchHandle(). On a phone
     with no taskbar that method is the only route to Circle to Search, and
     it needed a global build with the gesture bar hidden.
  3. makes the "startCircleToSearch" runnable call
     ContextualSearchManager.startContextualSearch(ENTRYPOINT_LONG_PRESS_NAV_HANDLE),
     the Android 15+ route system_server serves from
     config_defaultContextualSearchPackageName. The old ISystemUiProxy
     startAssistant call stays as the fallback when that throws.
  4. adds <uses-permission ACCESS_CONTEXTUAL_SEARCH> to the manifest
     (signature|privileged: the privapp allowlist entry comes from brina.sh).

usage: patch_cn_circle_to_search.py <APKEditor-decompiled OplusLauncher dir>
Exits 1 unless every step matches exactly once.
"""
import os
import re
import sys

PERM = 'android.permission.ACCESS_CONTEXTUAL_SEARCH'
NAV_HANDLE_ENTRYPOINT = 1  # ContextualSearchManager.ENTRYPOINT_LONG_PRESS_NAV_HANDLE
SKIP = r'(?:[ \t]*\.line \d+\n|[ \t]*\n)*'


def fail(msg):
    print(f"patch_cn_circle_to_search: {msg}")
    sys.exit(1)


def smali_files(root):
    for d, _, files in os.walk(root):
        for f in files:
            if f.endswith('.smali'):
                yield os.path.join(d, f)


def read(p):
    with open(p, encoding='utf-8') as f:
        return f.read()


def write(p, s):
    with open(p, 'w', encoding='utf-8') as f:
        f.write(s)


def method(s, sig_re):
    m = re.search(r'\.method [^\n]*' + sig_re + r'[^\n]*\n.*?\n\.end method', s, re.S)
    return m


def class_file(root, desc):
    """Lfoo/Bar; -> path of its smali file."""
    rel = desc[1:-1] + '.smali'
    for d, _, files in os.walk(root):
        p = os.path.join(d, rel)
        if os.path.isfile(p):
            return p
    return None


def patch_supported_gate(root):
    """Step 1. Returns the CN flag field, e.g. Lrq3;->O:Z."""
    gate = re.compile(
        r'[ \t]*sget-boolean (\w+), (L[\w/$]+;->[\w$]+:Z)\n' + SKIP +
        r'[ \t]*if-eqz \1, :\w+\n' +
        r'(?=(?:' + SKIP + r'[ \t]*[^\n.][^\n]*\n){1,6}?' + SKIP +
        r'[ \t]*const-string(?:/jumbo)? \w+, "com\.google\.android\.feature\.CONTEXTUAL_SEARCH"\n)')
    hits = []
    for p in smali_files(root):
        s = read(p)
        if 'com.google.android.feature.CONTEXTUAL_SEARCH"' in s:
            for m in gate.finditer(s):
                hits.append((p, m))
    if len(hits) != 1:
        fail(f"expected one CN gate before the CONTEXTUAL_SEARCH feature check, found {len(hits)}")
    p, m = hits[0]
    s = read(p)
    write(p, s[:m.start()] + s[m.end():])
    print(f"launcher: Circle to Search support no longer needs !CN_VERSION ({m.group(2)})")
    return m.group(2)


def patch_handle_gate(root, cn_field):
    """Step 2."""
    paths = [p for p in smali_files(root)
             if p.endswith('/com/android/launcher3/circlesearch/OplusHideNavHandleController$INSTANCE.smali')]
    if len(paths) != 1:
        fail(f"expected one OplusHideNavHandleController$INSTANCE.smali, found {len(paths)}")
    p = paths[0]
    s = read(p)
    m = method(s, r'isSupportCircleToSearchHandle\(\)Z')
    if not m:
        fail("isSupportCircleToSearchHandle not found")
    body = m.group(0)

    cn = re.compile(r'[ \t]*sget-boolean (\w+), ' + re.escape(cn_field) + r'\n' + SKIP + r'[ \t]*if-eqz \1, :\w+\n')
    body, n = cn.subn('', body)
    if n != 1:
        fail(f"isSupportCircleToSearchHandle: expected one {cn_field} check, found {n}")

    # The navigation-controller getter whose observer watches the hidden gesture bar setting.
    nav = re.compile(r'invoke-virtual \{\w+\}, (L[\w/$]+;)->([\w$]+)\(\)Z\n' + SKIP +
                     r'[ \t]*move-result (\w+)\n' + SKIP + r'[ \t]*(if-eqz \3, :\w+\n)')
    hidden = []
    for c in nav.finditer(body):
        cls, name = c.group(1), c.group(2)
        cp = class_file(root, cls)
        g = cp and method(read(cp), r' ' + re.escape(name) + r'\(\)Z')
        f = g and re.search(r'iget-object \w+, \w+, L[\w/$]+;->[\w$]+:(L[\w/$]+;)', g.group(0))
        op = f and class_file(root, f.group(1))
        if op and '"gesture_side_hide_bar_prevention_enable"' in read(op):
            hidden.append(c)
    if len(hidden) != 1:
        fail(f"isSupportCircleToSearchHandle: expected one hidden gesture bar check, found {len(hidden)}")
    c = hidden[0]
    body = body[:c.start(4)] + body[c.end(4):]

    write(p, s[:m.start()] + body + s[m.end():])
    print("launcher: isSupportCircleToSearchHandle no longer needs !CN_VERSION or a hidden gesture bar")


def patch_start(root):
    """Step 3."""
    hits = []
    for p in smali_files(root):
        s = read(p)
        if '"startCircleToSearch, fail: "' not in s or '"invocation_type"' not in s:
            continue
        m = method(s, r' run\(\)V')
        if m and 'startAssistant(Landroid/os/Bundle;)V' in m.group(0):
            hits.append((p, s, m))
    if len(hits) != 1:
        fail(f"expected one startCircleToSearch runnable, found {len(hits)}")
    p, s, m = hits[0]
    body = m.group(0)
    ctx = re.search(r'iget-object \w+, p0, (L[\w/$]+;->[\w$]+:Landroid/content/Context;)', body)
    loc = re.search(r'\n([ \t]*)\.locals (\d+)\n', body)
    if not ctx or not loc or int(loc.group(2)) < 2:
        fail("startCircleToSearch runnable: no Context field or too few registers")
    inject = f"""
    :try_start_brina_cts
    iget-object v0, p0, {ctx.group(1)}
    const-class v1, Landroid/app/contextualsearch/ContextualSearchManager;
    invoke-virtual {{v0, v1}}, Landroid/content/Context;->getSystemService(Ljava/lang/Class;)Ljava/lang/Object;
    move-result-object v0
    check-cast v0, Landroid/app/contextualsearch/ContextualSearchManager;
    const/4 v1, {hex(NAV_HANDLE_ENTRYPOINT)}
    invoke-virtual {{v0, v1}}, Landroid/app/contextualsearch/ContextualSearchManager;->startContextualSearch(I)V
    :try_end_brina_cts
    .catch Ljava/lang/Throwable; {{:try_start_brina_cts .. :try_end_brina_cts}} :catch_brina_cts
    return-void
    :catch_brina_cts
"""
    body = body[:loc.end()] + inject + body[loc.end():]
    write(p, s[:m.start()] + body + s[m.end():])
    print(f"launcher: startCircleToSearch goes through ContextualSearchManager ({os.path.relpath(p, root)})")


def patch_manifest(root):
    """Step 4."""
    p = os.path.join(root, 'AndroidManifest.xml')
    s = read(p)
    if f'"{PERM}"' in s:
        print("launcher: manifest already requests ACCESS_CONTEXTUAL_SEARCH")
        return
    m = re.search(r'\n([ \t]*)<uses-permission ', s)
    if not m:
        fail("no <uses-permission> in AndroidManifest.xml")
    s = s[:m.start()] + f'\n{m.group(1)}<uses-permission android:name="{PERM}" />' + s[m.start():]
    write(p, s)
    print("launcher: manifest requests ACCESS_CONTEXTUAL_SEARCH")


if __name__ == '__main__':
    if len(sys.argv) != 2 or not os.path.isdir(sys.argv[1]):
        sys.exit(__doc__)
    root = sys.argv[1]
    field = patch_supported_gate(root)
    patch_handle_gate(root, field)
    patch_start(root)
    patch_manifest(root)
