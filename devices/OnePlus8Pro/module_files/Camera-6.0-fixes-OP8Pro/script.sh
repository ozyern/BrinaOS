# !/bin/bash
# Oplus Camera 6.0 (6.070.113) for Android 17 ports on the OnePlus 8 Pro.
#
# The 8 Pro's stock odm has no Oplus camera config and none of the libraries the
# newer Oplus camera apps need: it was made for the old OnePlusCamera. This adds
# a working set taken from a ColorOS 17 port for the IN2023:
#   - odm: configs for the 8 Pro's own sensors, the APS libraries, and
#     in2023-vendor-tags.properties (camera HAL tag name -> id)
#   - com.oplus.camera.unit.sdk.jar patched for the IN2023, which reads that map
#   - the camera app, its JNI libraries and its permissions
# The app, the SDK and the odm files belong together. The stock OnePlusCamera
# stays installed next to it.
#
# op8pro_camera=7.0 in bin/port_config (EXPERIMENTAL, not proven on a phone)
# keeps the odm files but uses the port's own Camera 7.0, with the same IN2023
# hooks moved into its SDK by bin/patch_camera7_op8pro.py. If that SDK does not
# match, Camera 6.0 is installed.
cam8p_url=https://github.com/ozyern/BrinaOS/releases/download/camera-6.0-op8pro/Camera-6.0-fixes-OP8Pro.zip
cam8p_sha256=48cf19641083ef069425495bfcc45314f84cf67a6faca13c6a27d38108c596e5

if [[ ${port_android_version:-0} -ne 17 ]];then
    yellow "Camera 6.0 for the 8 Pro is for Android 17 ports -- skipping on Android ${port_android_version}"
    return 0
fi

cam8p_img=build/portrom/images
cam8p_dir=devices/OnePlus8Pro/module_files/Camera-6.0-fixes-OP8Pro
cam8p_cache=cache/Camera-6.0-fixes-OP8Pro
cam8p_zip=
for cam8p_try in "${cam8p_dir}/files.zip" "${cam8p_cache}/files.zip" download;do
    if [[ ${cam8p_try} == download ]];then
        cam8p_try="${cam8p_cache}/files.zip"
        mkdir -p "${cam8p_cache}"
        curl -fL "${cam8p_url}" -o "${cam8p_try}" || rm -f "${cam8p_try}"
    fi
    if [[ -f "${cam8p_try}" ]] && echo "${cam8p_sha256}  ${cam8p_try}" | sha256sum -c --status;then
        cam8p_zip="${cam8p_try}"
        break
    fi
done
if [[ -z "${cam8p_zip}" ]];then
    error "8 Pro camera: payload missing or checksum mismatch -- keeping the stock camera"
    return 0
fi

rm -rf tmp/cam8p; mkdir -p tmp/cam8p
if ! unzip -oq "${cam8p_zip}" -d tmp/cam8p;then
    error "8 Pro camera: could not unpack the payload -- keeping the stock camera"
    rm -rf tmp/cam8p
    return 0
fi

cam8p_ver=6.0
if [[ "$(sed -n 's/^op8pro_camera=//p' bin/port_config | tr -d '[:space:]')" == 7.0 ]];then
    cam8p_apex=$(find ${cam8p_img} -path "*/apex/*" \( -name "com.oplus.camera.app*.apex" -o -name "com.oplus.camera.app*.capex" \) 2>/dev/null | head -n1)
    cam8p_c7=tmp/cam8p/camera7
    mkdir -p ${cam8p_c7}
    if [[ -n "${cam8p_apex}" ]] && unzip -oq "${cam8p_apex}" apex_payload.img -d ${cam8p_c7} && \
       extract.erofs -x -i ${cam8p_c7}/apex_payload.img -o ${cam8p_c7}/out >/dev/null 2>&1;then
        cam8p_src=$(find ${cam8p_c7}/out -type f -path "*/app/OplusCamera/OplusCamera.apk" | head -n1)
        cam8p_src=${cam8p_src%/app/OplusCamera/OplusCamera.apk}
        cam8p_jar="${cam8p_src}/javalib/com.oplus.camera.unit.sdk.jar"
        # One dex only: the hooks are assembled back into classes.dex.
        if [[ -n "${cam8p_src}" && -d "${cam8p_src}/lib64" && -f "${cam8p_jar}" ]] && \
           [[ $(unzip -Z1 "${cam8p_jar}" | grep -c '\.dex$') -eq 1 ]] && \
           unzip -oq "${cam8p_jar}" classes.dex -d ${cam8p_c7} && \
           java -jar bin/apktool/baksmali-3.0.5.jar d --di false ${cam8p_c7}/classes.dex -o ${cam8p_c7}/smali && \
           python3 bin/patch_camera7_op8pro.py ${cam8p_c7}/smali devices/OnePlus8Pro/camera7_sdk && \
           java -jar bin/apktool/smali-3.0.5.jar a --api 28 ${cam8p_c7}/smali -o ${cam8p_c7}/classes.dex && \
           (cd ${cam8p_c7} && zip -q0 "${OLDPWD}/${cam8p_jar}" classes.dex) && \
           python3 bin/patch_camera7_op8pro.py --config tmp/cam8p/odm/etc/camera/config;then
            # Swap the 6.0 app, SDK and JNI libraries in the payload for these.
            # Not in priv-app: a permission missing from its allowlist stops the boot.
            rm -rf tmp/cam8p/my_product/{lib64,priv-app/OplusCameraV6} \
                   tmp/cam8p/my_product/product_overlay/framework/com.oplus.camera.*.jar \
                   tmp/cam8p/my_product/product_overlay/etc/permissions/com.oplus.camera.unit.sdk_product.xml
            mkdir -p tmp/cam8p/my_product/app/OplusCamera/lib/arm64
            cp -f "${cam8p_src}/app/OplusCamera/OplusCamera.apk" tmp/cam8p/my_product/app/OplusCamera/
            cp -f "${cam8p_src}"/lib64/*.so tmp/cam8p/my_product/app/OplusCamera/lib/arm64/
            cp -f "${cam8p_jar}" tmp/cam8p/my_product/product_overlay/framework/
            cam8p_ver=7.0
        fi
    fi
    [[ ${cam8p_ver} == 7.0 ]] || yellow "8 Pro camera: Camera 7.0 could not be prepared from this port -- using 6.0"
    rm -rf ${cam8p_c7}
fi

# Drop every other com.oplus.camera and CameraUnit SDK the port brought along.
find ${cam8p_img}/{my_product,my_stock,product,system_ext} -type d \( -name OplusCamera -o -name OplusCameraV6 \) -prune -exec rm -rf {} + 2>/dev/null
find ${cam8p_img} -path "*/apex/*" \( -name "com.oplus.camera.app*.apex" -o -name "com.oplus.camera.app*.capex" \) -delete 2>/dev/null
rm -f ${cam8p_img}/my_product/product_overlay/framework/com.oplus.camera.*.jar \
      ${cam8p_img}/my_product/product_overlay/framework/oat/*/com.oplus.camera.* \
      ${cam8p_img}/my_product/etc/permissions/com.oplus.camera.unit.sdk.xml
# brina.sh writes this one with one library per line; keep its other entries.
cam8p_perm=${cam8p_img}/my_product/product_overlay/etc/permissions/com.oplus.camera.unit.sdk.xml
[[ -f "${cam8p_perm}" ]] && sed -i '/camera\.unit\.sdk/d' "${cam8p_perm}"

cp -rf tmp/cam8p/odm tmp/cam8p/my_product ${cam8p_img}/
if [[ ${cam8p_ver} == 7.0 ]];then
    rm -f ${cam8p_img}/my_product/product_overlay/etc/permissions/com.oplus.camera.unit.sdk_product.xml
    {
        echo '<?xml version="1.0" encoding="utf-8"?>'
        echo '<permissions>'
        echo '    <library name="com.oplus.camera.unit.sdk" file="/product/framework/com.oplus.camera.unit.sdk.jar" />'
        echo '    <library name="com.oppo.camera.unit.sdk" file="/product/framework/com.oplus.camera.unit.sdk.jar" />'
        echo '    <library name="androidx.camera.extensions.impl" file="/system_ext/framework/androidx.camera.extensions.impl.jar" />'
        echo '</permissions>'
    } > "${cam8p_perm}"
fi
# These are normally in the 8 Pro's own vendor; its copies win.
mkdir -p ${cam8p_img}/vendor/lib64
for cam8p_lib in tmp/cam8p/vendor_if_missing/lib64/*.so;do
    [[ -e ${cam8p_img}/vendor/lib64/${cam8p_lib##*/} || -e ${cam8p_img}/odm/lib64/${cam8p_lib##*/} ]] || \
        cp -f "${cam8p_lib}" ${cam8p_img}/vendor/lib64/
done

# The camera opens photos in com.coloros.gallery3d. Ports without that gallery
# (OxygenOS) get a small app of that name that passes the photo on.
if ! find ${cam8p_img} -type f \( -name "OppoGallery2.apk" -o -name "OplusGallery*.apk" \) -print -quit 2>/dev/null | grep -q .;then
    mkdir -p ${cam8p_img}/my_product/app/OplusGalleryRedirect
    cp -f tmp/cam8p/gallery_redirect/OplusGalleryRedirect.apk ${cam8p_img}/my_product/app/OplusGalleryRedirect/
fi

# Apps can only load the APS libraries with these labels, and contextpatch.py
# would guess them from neighbouring files. It keeps entries that exist already.
for cam8p_part in odm vendor;do
    cam8p_fc=${cam8p_img}/config/${cam8p_part}_file_contexts
    [[ -f "${cam8p_fc}" ]] || continue
    awk -v p="/${cam8p_part}/" 'NR==FNR{if(index($1,p)==1){n[$1]=$0};next} !($1 in n){print} END{for(k in n)print n[k]}' \
        tmp/cam8p/labels.txt "${cam8p_fc}" > tmp/cam8p/fc && cat tmp/cam8p/fc > "${cam8p_fc}"
done
cam8p_pub=${cam8p_img}/vendor/etc/public.libraries.txt
if [[ -f "${cam8p_pub}" ]];then
    [[ -n $(tail -c1 "${cam8p_pub}") ]] && echo >> "${cam8p_pub}"
    for cam8p_lib in libAlgoProcess.so libancbase_rt_bokeh.so libAncHumBokeh.so libsnpe_loader.so libstblur_api.so libaiboost.so;do
        grep -qE "^${cam8p_lib//./\\.}([[:space:]]|$)" "${cam8p_pub}" || echo "${cam8p_lib}" >> "${cam8p_pub}"
    done
fi

# Lets the HAL treat the Oplus camera as a privileged client.
cam8p_prop=${cam8p_img}/odm/build.prop
if [[ -f "${cam8p_prop}" ]];then
    sed -i '/^persist\.vendor\.camera\.privapp\.list=/d' "${cam8p_prop}"
    [[ -n $(tail -c1 "${cam8p_prop}") ]] && echo >> "${cam8p_prop}"
    echo "persist.vendor.camera.privapp.list=org.codeaurora.snapcam,com.oplus.camera" >> "${cam8p_prop}"
fi

rm -rf tmp/cam8p
green "8 Pro camera: Oplus Camera ${cam8p_ver} installed with its IN2023 SDK, configs and libraries"
unset cam8p_url cam8p_sha256 cam8p_img cam8p_dir cam8p_cache cam8p_zip cam8p_try cam8p_perm cam8p_lib cam8p_part cam8p_fc cam8p_pub cam8p_prop cam8p_ver cam8p_apex cam8p_c7 cam8p_src cam8p_jar
