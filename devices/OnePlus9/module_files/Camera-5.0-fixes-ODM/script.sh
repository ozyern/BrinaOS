# !/bin/bash
# Camera ODM fixes for the OnePlus 9 (LE211x).
#
# The shared upstream module carries the 9 Pro's configs: a 3.3x telephoto
# (sat.tele.support=1) and IMX789 4000x3008 sizes. The OnePlus 9 has no
# telephoto and an IMX689 (4000x3000), so the camera asks the HAL for streams
# that do not exist. Use toraidl/coloros_port's OnePlus 9 payload instead: same
# libraries, but its own four files in odm/etc/camera/config.
cam9_url=https://github.com/toraidl/coloros_port/releases/download/assets/OnePlus9_camera5.0-fix_odm.zip
cam9_sha256=41af2d632f3c45be3466e39eaed781dcdd8e0bc424a1f361ecf7641ef3f505f9
# Not cache/Camera-5.0-fixes-ODM: that one may hold the 9 Pro files.
cam9_cache=cache/OnePlus9-Camera-5.0-fixes-ODM
cam9_cfg=build/portrom/images/odm/etc/camera/config/oplus_camera_config

mkdir -p "${cam9_cache}"
if ! echo "${cam9_sha256}  ${cam9_cache}/files.zip" | sha256sum -c --status 2>/dev/null;then
    curl -fL "${cam9_url}" -o "${cam9_cache}/files.zip"
fi
if echo "${cam9_sha256}  ${cam9_cache}/files.zip" | sha256sum -c --status 2>/dev/null;then
    rm -rf "${cam9_cache}/files"
    unzip -oq "${cam9_cache}/files.zip" -d "${cam9_cache}/files"
    cp -rf "${cam9_cache}/files/"* build/portrom/images/
    # The 9 Pro payload has this tag and brina.sh turns it on for the new camera
    # UI; the OnePlus 9 one lacks it, so brina.sh would skip it.
    if [[ -f "${cam9_cfg}" ]] && ! grep -q '"com.oplus.camera.integration.ui.support"' "${cam9_cfg}";then
        python3 -I - "${cam9_cfg}" <<'PYEOF' || error "OnePlus 9 camera: could not add the integration.ui.support tag"
import json, sys
p = sys.argv[1]
s = open(p, encoding="utf-8", newline="").read()
json.loads(s)
end = s.rindex("]")
s = s[:end].rstrip() + ',\n{\n"VendorTag": "com.oplus.camera.integration.ui.support",\n"Type": "Byte",\n"Count": "1",\n"Value": "0"\n}\n' + s[end:]
json.loads(s)
open(p, "w", encoding="utf-8", newline="").write(s)
PYEOF
    fi
    green "OnePlus 9 camera: ODM fixes with the OnePlus 9's own sensor configs"
else
    rm -f "${cam9_cache}/files.zip"
    error "OnePlus 9 camera payload download failed or checksum mismatch -- keeping the stock OnePlus 9 odm"
fi
unset cam9_url cam9_sha256 cam9_cache cam9_cfg
