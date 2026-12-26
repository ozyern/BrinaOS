#!/bin/bash

#  brina.sh — the ColorOS Porting Project 💋
#
#  "Say you're mine, I think it's called manifesting."
#  Feed it a base ROM and a port ROM, walk away, come back to a
#  flashable zip. Espresso in, ColorOS out.
#
#  Usage:  ./brina.sh [--Brina] [--display-fix] <BASEROM> <PORTROM> [PORTROM2] [PARTS]
#          --Brina applies the BrinaOS branding (wordmark, OTA card, setup-wizard
#          theme, boot animation, Sabrina build props). Omit it for a clean port.
#          --display-fix turns on display_fix (replacement LCD panels: 60 Hz lock,
#          vivid colour, touch game mode, ADFR off), same as display_fix=true in
#          bin/port_config. The flags can be combined and go in any position.
#  Setup:  ./willpower.sh   (run this first -- it installs the deps)
#  Helpers live in caffeine.sh.
#
#  For A-only and V/A-B (not tested) devices.
#  Based on Android 14.
#
#  Test Base ROM: OnePlus 9 (OxygenOS 14.0.0.1920)
#  Test Port ROM: OnePlus 15 (OxygenOS 16.0.10.500), OPPO Find X9 Ultra (ColorOS 16.0.10.500),
#                 realme GT8 Pro  (realmeUI 16.0.7.205)
#
#  Please please please read the docs before you flash. 🥺

build_user="Sabrina Carpenter"
build_host="ReVork"

# BrinaOS branding is opt-in. --Brina (anywhere in the args) turns it on; without
# it the script produces a clean port with none of the BrinaOS cosmetics. Pull the
# flag out of the args first so the positional BASEROM/PORTROM below still line up.
# --display-fix does the same for display_fix (replacement LCD panels), so it
# can go on the command line next to --Brina instead of editing bin/port_config.
brina_mode=false
display_fix_cli=false
_args=()
for _a in "$@"; do
    case "$_a" in
        --Brina|--brina) brina_mode=true ;;
        --display-fix|--display_fix) display_fix_cli=true ;;
        *) _args+=("$_a") ;;
    esac
done
set -- "${_args[@]}"

# Base ROM and Port ROM are passed as external arguments
baserom="$1"
portrom="$2"
portrom2="$3"
portparts="$4"
work_dir=$(pwd)
tools_dir=${work_dir}/bin/$(uname)/$(uname -m)
globalise=false
export PATH=$(pwd)/bin/$(uname)/$(uname -m)/:$(pwd)/otatools/bin/:$PATH

# Import the caffeine — logging, patching helpers, the whole espresso shot
source caffeine.sh

banner

check unzip aria2c 7z zip java python3 zstd bc xmlstarlet


# Can be changed in bin/port_config
port_partition=$(grep "partition_to_port" bin/port_config |cut -d '=' -f 2)
super_list=$(grep "possible_super_list" bin/port_config |cut -d '=' -f 2)
repackext4=$(grep "repack_with_ext4" bin/port_config |cut -d '=' -f 2)
super_extended=$(grep "super_extended" bin/port_config |cut -d '=' -f 2)
pack_method=$(grep "pack_method" bin/port_config | cut -d '=' -f 2)
display_fix=$(grep "^display_fix=" bin/port_config | cut -d '=' -f 2)
[[ ${display_fix_cli} == true ]] && display_fix=true
if [[ ${repackext4} == true ]]; then
    pack_type=EXT
else
    pack_type=EROFS
fi

if [ ${globalise} == true ] && [ ! $portrom2 ];then
    error "A second rom was not entered. Please use a ColorOS global rom with the same major version as your primary rom."
    exit
fi

# Check if local package or link
if [ ! -f "${baserom}" ] && [ "$(echo $baserom |grep http)" != "" ];then
    blue "Download link detected -- grabbing it, no nonsense.."
    aria2c -c --max-download-limit=1024M --file-allocation=none -s10 -x10 -j10 ${baserom}
    baserom=$(basename ${baserom} | sed 's/\?t.*//')
    if [ ! -f "${baserom}" ];then
        error "Download failed -- that link left me on read."
        exit 1
    fi
elif [ -f "${baserom}" ];then
    green "BASEROM: ${baserom}"
else
    error "BASEROM: Invalid parameter"
    exit 1
fi

if [ ! -f "${portrom}" ] && [ "$(echo ${portrom} |grep http)" != "" ];then
    blue "Download link detected -- grabbing it, no nonsense.."
    if [ "$(/usr/bin/echo $portrom | grep downloadCheck)" != "" ];then
        blue "downloadCheck link detected! Following it to the real one..."
        portrom=$(curl -Lsv -I --compressed -H "userId: oplus-ota|16002018" -H "User-Agent: okhttp/3.12.12" -H "Accept: */*" -H "Connection: Keep-Alive" "${portrom}" 2>&1 | grep -i "< location:" | awk '{print $3}' | tr -d '\r')
    fi
    aria2c -c --max-download-limit=1024M --file-allocation=none -s10 -x10 -j10 ${portrom}
    portrom=$(basename ${portrom} | sed 's/\.zip.*/.zip/')
    if [ ! -f "${portrom}" ];then
        error "Download failed -- that link left me on read."
        exit 1
    fi
elif [ -f "${portrom}" ];then
    green "PORTROM: ${portrom}"
else
    error "PORTROM: Invalid parameter"
    exit 1
fi

if [ "$(echo $baserom |grep ColorOS_)" != "" ];then
    device_code=$(basename $baserom |cut -d '_' -f 2)
else
    device_code="op8t"
fi

sparkle "🫀  vetting the ROMs"

blue "Validating BASEROM.. (we don't just let anyone in)"

# Detect base rom type
if unzip -l "${baserom}" | grep -q "payload.bin"; then
    baserom_type="payload"
    oplus_hex_nv_id=$(unzip -p "${baserom}" META-INF/com/android/metadata 2>/dev/null | grep "oplus_hex_nv_id=" | cut -d= -f2)
elif unzip -l "${baserom}" | grep -Eq "br$"; then
    baserom_type="br"
    oplus_hex_nv_id=$(unzip -p "${baserom}" META-INF/com/android/metadata 2>/dev/null | grep "oplus_hex_nv_id=" | cut -d= -f2)
elif unzip -l "${baserom}" | grep -Eq "\.img$"; then
    baserom_type="img"
else
    error "payload.bin / *.br / *.img not found, please use official OTA or fastboot package."
    exit 1
fi

green "Detected base package type: ${baserom_type}"


echo $portrom2
if [ ! -f "${portrom2}" ] && [ "$(echo ${portrom2} |grep http)" != "" ];then
    blue "Download link detected -- grabbing it, no nonsense.."
    if [ "$(/usr/bin/echo $portrom2 | grep downloadCheck)" != "" ];then
        blue "downloadCheck link detected! Following it to the real one..."
        portrom2=$(curl -Lsv -I --compressed -H "userId: oplus-ota|16002018" -H "User-Agent: okhttp/3.12.12" -H "Accept: */*" -H "Connection: Keep-Alive" "${portrom2}" 2>&1 | grep -i "< location:" | awk '{print $3}' | tr -d '\r')
    fi
    aria2c -c --max-download-limit=1024M --file-allocation=none -s10 -x10 -j10 ${portrom2}
    portrom2=$(basename ${portrom2} | sed 's/\.zip.*/.zip/')
    if [ ! -f "${portrom2}" ];then
        error "Download failed -- that link left me on read."
        exit 1
    fi
fi
blue "Validating PORTROM.. (bed chem pending)"
echo $portrom2
# Detect port rom type
if unzip -l "${portrom}" | grep -q "payload.bin"; then
    portrom_type="payload"
elif unzip -l "${portrom}" | grep -Eq "\.img$"; then
    portrom_type="img"
else
    error "payload.bin or *.img not found, please use an official ROM package containing system.img as PORTROM."
    exit 1
fi

# Extract version info (only if metadata exists)
if unzip -l "${portrom}" | grep -q "META-INF/com/android/metadata"; then
    version_name=$(unzip -p "${portrom}" META-INF/com/android/metadata 2>/dev/null | grep "version_name=" | cut -d= -f2)
    ota_version=$(unzip -p "${portrom}" META-INF/com/android/metadata 2>/dev/null | grep "ota_version=" | cut -d= -f2)
else
    version_name="$(basename ${portrom%.*})"
    ota_version="V16.0.0"
fi

green "ROM validation passed. Type: ${portrom_type}"
[[ -n "${version_name}" ]] && echo "Version name: ${version_name}"


if [[ -n $portrom2 ]];then
    mix_port=true
fi

if [[ -n $portparts ]];then
    mix_port_part=($portparts)
else
    mix_port_part=("my_product" "my_engineering" "my_stock" "my_heytap" "my_carrier" "my_region" "my_bigball" "my_manifest" "product")
fi

if [[ $mix_port == true ]];then
    blue "Mixed port mode"
    blue "Validating PORTROM.. (bed chem pending)"
    if unzip -l ${portrom2} | grep  -q "payload.bin"; then
        green "ROM validation passed."
        portrom2_type="payload"
    version_name2=$(unzip -p ${portrom2} META-INF/com/android/metadata | grep "version_name=" | cut -d = -f2)
    elif unzip -l "${portrom2}" | grep -Eq "\.img$"; then
        portrom2_type="img"
        version_name2="$(basename "${portrom2%.*}")"
    else
        error "payload.bin or *.img not found, please use an official ROM package containing system.img as PORTROM."
        exit 1
    fi
fi
green "ROM validation passed. They're a match."

sparkle "🧹  clearing the aftermath"

blue "Cleaning up.."

rm -rf app
rm -rf tmp
rm -rf config
rm -rf build/baserom/
rm -rf build/portrom/
find . -type d -name 'ColorOS_*' -prune -exec rm -rf {} +

green "Files cleaned up. Spotless -- not a trace left."
mkdir -p build/baserom/images/

mkdir -p build/portrom/images/

mkdir tmp
export TMPDIR=$work_dir/tmp/

sparkle "📦  unpacking the BASEROM"
# ===== Extract BASEROM =====
if [[ ${baserom_type} == 'payload' ]]; then
    blue "Extracting files from BASEROM [payload.bin]"   
    payload_dumper -o build/baserom/images/ "${baserom}" || { error "payload_dumper failed on the BASEROM"; exit 1; }
    green "[payload.bin] extracted."

elif [[ ${baserom_type} == 'br' ]]; then
    blue "Extracting files from BASEROM [*.new.dat.br]"
    unzip -q "${baserom}" -d build/baserom || \
        error "Extracting [new.dat.br] error"
    green "[new.dat.br] extracted."

    blue "Unpacking BASEROM [new.dat.br]"
    # Fix filenames with numbers
    for file in build/baserom/*; do
        filename=$(basename -- "$file")
        extension="${filename##*.}"
        name="${filename%.*}"

        if [[ $name =~ [0-9] ]]; then
            new_name=$(echo "$name" | sed 's/[0-9]\+\(\.[^0-9]\+\)/\1/g' | sed 's/\.\./\./g')
            mv -fv "$file" "build/baserom/${new_name}.${extension}"
        fi
    done

    # Convert to .img
    for i in ${super_list}; do 
        if [[ -f build/baserom/${i}.new.dat.br ]]; then
            ${tools_dir}/brotli -d build/baserom/${i}.new.dat.br >/dev/null 2>&1
            python3 ${tools_dir}/sdat2img.py \
                build/baserom/${i}.transfer.list \
                build/baserom/${i}.new.dat \
                build/baserom/images/${i}.img >/dev/null 2>&1
            rm -rf build/baserom/${i}.new.dat* build/baserom/${i}.transfer.list build/baserom/${i}.patch.*
        fi
    done
    green "[new.dat.br] unpack complete."

elif [[ ${baserom_type} == 'img' ]]; then
    blue "Extracting BASEROM containing .img files"
    mkdir -p build/baserom/images/
    unzip -q "${baserom}" -d build/baserom/tmp/ || \
        error "Extracting BASEROM error"
    # Move all img files
    find build/baserom/tmp/ -type f -name "*.img" -exec mv -fv {} build/baserom/images/ \;
    rm -rf build/baserom/tmp/
    green "[*.img] extracted."
else
    error "Unknown base package type: ${baserom_type}"
    exit 1
fi


sparkle "🎁  unpacking the PORTROM"
finish_port_extract() {
    if [[ -z $(find "$1" -type f \( -name "system.img" -o -name "system_a.img" \) -size +0 -print -quit) ]];then
        error "PORTROM extraction failed: no system image (disk full or damaged zip?)"
        exit 1
    fi
    rm -rf "$2"
    mv "$1" "$2" || exit 1
}
# ===== Extract PORTROM =====
# build/<rom>/ is reused by later builds, so extract into a .partial folder and
# rename it when done: an interrupted run must not leave a half-filled cache.
if [[ -n ${version_name} ]] && [[ -d build/${version_name} && ! -s build/${version_name}/system.img && ! -s build/${version_name}/system_a.img ]]; then
    yellow "build/${version_name} is incomplete, extracting again"
    rm -rf "build/${version_name}"
fi
if [[ -n ${version_name} ]] && [[ -d build/${version_name} ]]; then 
    blue "Cached ${version_name} folder detected, copying..."
    IFS=',' read -ra PARTS <<< "$port_partition"
    for i in "${PARTS[@]}"; do
        cp -rfv "build/${version_name}/${i}.img" build/portrom/images/
    done

else
    port_partial="build/${version_name}.partial"
    rm -rf "${port_partial}"
    mkdir -p "${port_partial}" build/portrom/images/

    if [[ ${portrom_type} == 'payload' ]]; then
        blue "Extracting PORTROM [payload.bin]"
        payload_dumper -i "${port_partition}" -o "${port_partial}/" "${portrom}" || { error "payload_dumper failed on the PORTROM"; exit 1; }
        finish_port_extract "${port_partial}" "build/${version_name}"
        cp -rfv build/${version_name}/*.img build/portrom/images/
        green "[payload.bin] extracted."

    elif [[ ${portrom_type} == 'img' ]]; then
        blue "Extracting PORTROM containing .img files"
        # Convert comma-separated partition names to array
        IFS=',' read -ra PARTS <<< "$port_partition"

        # Build extract args
        declare -a unzip_targets=()
        for part in "${PARTS[@]}"; do
          unzip_targets+=("${part}.img" "${part}_a.img" "${part}_b.img")
        done

        blue "Extracting specific img files from PORTROM"

        # Only extract img files for specified partitions
        unzip -q "${portrom}" "${unzip_targets[@]}" -d "${port_partial}/" || \
        error "Failed to extract specified img files from PORTROM."

         green "Selected partitions extracted successfully."
        finish_port_extract "${port_partial}" "build/${version_name}"
        find "build/${version_name}/" -type f -name "*.img" -exec cp -fv {} build/portrom/images/ \;
        green "[*.img] extracted."

    else
        error "Unknown port package type: ${portrom_type}"
        exit 1
    fi
fi

if [[ -n ${version_name2} ]] && [[ -d build/${version_name2} ]];then 
    blue "cached ${version_name2} folder detected, copying"
    #IFS=',' read -ra PARTS <<< "$port_partition"
    for i in "${mix_port_part[@]}"; do
        # if [[ -f build/${version_name}/${i}_patched.img ]];then
        #     skip_list2+=("$i")
        #     cp -rfv build/${version_name}/${i}_patched.img build/portrom/images/${i}.img
        #else 
            cp -rfv build/${version_name2}/${i}.img build/portrom/images/
        #fi
    done
elif [[ -n ${version_name2} ]];then
    if [[ ${portrom2_type} == 'payload' ]]; then
        blue "Extracting files from PORTROM [payload.bin]"
        mkdir -p build/${version_name2}/
        payload_dumper -i ${port_partition} -o build/${version_name2}/ "$portrom2" || { error "payload_dumper failed on PORTROM2"; rm -rf "build/${version_name2:?}"; exit 1; }
        for i in "${mix_port_part[@]}"; do
            cp -rfv build/${version_name2}/${i}.img build/portrom/images/
        done
    elif [[ ${portrom2_type} == 'img' ]]; then
        blue "Extracting PORTROM containing .img files"
        # Convert comma-separated partition names to array
        IFS=',' read -ra PARTS <<< "$port_partition"

        # Build extract args
        declare -a unzip_targets=()
        for part in "${PARTS[@]}"; do
          unzip_targets+=("${part}.img" "${part}_a.img" "${part}_b.img")
        done

        blue "Extracting specific img files from PORTROM"

        # Only extract img files for specified partitions
        unzip -q "${portrom2}" "${unzip_targets[@]}" -d "build/${version_name2}/" || \
        error "Failed to extract specified img files from PORTROM."

         green "Selected partitions extracted successfully."
        find "build/${version_name2}/" -type f -name "*.img" -exec cp -fv {} build/portrom/images/ \;
        green "[*.img] extracted."
    fi
fi

if [[ -n ${version_name} ]] && [[ -n ${version_name2} ]];then
    app_patch_folder=${version_name2}
elif [[ -n ${version_name} ]];then
    app_patch_folder=${version_name}
fi

# build/<rom>/patched/ caches APKs/jars by file name only. A cached copy made by
# an older brina.sh silently skips every later patching fix (an EEA build reused
# a pre-apk_swap_dex SystemUI.apk -> SystemUI crash loop, no status bar,
# lockscreen or gestures). Drop the cache whenever the patching code changes.
if [[ -n ${app_patch_folder} ]];then
    patch_stamp=$(cat brina.sh caffeine.sh bin/*.py 2>/dev/null | sha256sum | cut -d' ' -f1)
    if [[ -d build/${app_patch_folder}/patched && "$(cat build/${app_patch_folder}/patched/.brina_stamp 2>/dev/null)" != "${patch_stamp}" ]];then
        yellow "Patch scripts changed since build/${app_patch_folder}/patched was made, discarding cached APKs"
        rm -rf build/${app_patch_folder}/patched
    fi
    mkdir -p build/${app_patch_folder}/patched
    echo "${patch_stamp}" > build/${app_patch_folder}/patched/.brina_stamp
fi

for part in system product system_ext my_product my_manifest;do
    extract_partition build/baserom/images/${part}.img build/baserom/images    
done

# Move those to portrom folder. We need to pack those imgs into final port rom
for image in vendor odm my_company my_preload system_dlkm vendor_dlkm my_engineering;do
    if [ -f build/baserom/images/${image}.img ];then
        mv -f build/baserom/images/${image}.img build/portrom/images/${image}.img

        # Extracting vendor at first, we need to determine which super parts to pack from Baserom fstab. 
        extract_partition build/portrom/images/${image}.img build/portrom/images/

    fi
done

if [ ! -d build/portrom/images/system_dlkm ];then
        super_list="system system_ext vendor product my_product odm my_engineering my_stock my_heytap my_carrier my_region my_bigball my_manifest my_company my_preload"
fi
# Extract the partitions list that need to pack into the super.img
#super_list=$(sed '/^#/d;/^\//d;/overlay/d;/^$/d;/\^loop/d' build/portrom/images/vendor/etc/fstab.qcom \
#                | awk '{ print $1}' | sort | uniq)

# Unpack images
sparkle "🪶  feather-light unpacking"
green "Starting extract portrom partition from img"
extract_pids=()
for part in ${super_list};do
    # Check if in skip_list1 or skip_list2
#    if [[ " ${skip_list1[@]} " =~ " ${part} " ]] || [[ " ${skip_list2[@]} " =~ " ${part} " ]]; then
 #       yellow "Skip [${part}], already reused from patched image"
  #      continue
   # fi
    # Skip already extracted parts from BASEROM
    if [[ ! -d build/portrom/images/${part} ]]; then
        blue "Extracting [${part}]"

        (
        extract_partition "${work_dir}/build/portrom/images/${part}.img" "${work_dir}/build/portrom/images/" && \
        rm -rf "${work_dir}/build/baserom/images/${part}.img"
        ) &
        extract_pids+=("$!")
    else
        yellow "Skip extracting [${part}] from PORTROM"
    fi
done
# A bare `wait` hides failures: the build went on with a missing partition.
for extract_pid in "${extract_pids[@]}";do
    wait "${extract_pid}" || { error "Extracting a PORTROM partition failed (disk full or damaged image?)"; exit 1; }
done
unset extract_pids extract_pid
rm -rf config

blue "Fetching ROM build prop."

# Android version
base_android_version=$(< build/baserom/images/system/system/build.prop grep "ro.build.version.release" |awk 'NR==1' |cut -d '=' -f 2)
port_android_version=$(< build/portrom/images/system/system/build.prop grep "ro.build.version.release" |awk 'NR==1' |cut -d '=' -f 2)
green "Android Version: BASEROM:[Android ${base_android_version}], PORTROM [Android ${port_android_version}]"

# SDK version
base_android_sdk=$(< build/baserom/images/system/system/build.prop grep "ro.system.build.version.sdk" |awk 'NR==1' |cut -d '=' -f 2)
port_android_sdk=$(< build/portrom/images/system/system/build.prop grep "ro.system.build.version.sdk" |awk 'NR==1' |cut -d '=' -f 2)
green "SDK Version: BASEROM: [SDK ${base_android_sdk}], PORTROM: [SDK ${port_android_sdk}]"

# ROM version
base_rom_version=$(<  build/baserom/images/my_manifest/build.prop grep "ro.build.display.ota" | awk 'NR==1' | cut -d '=' -f 2 | cut -d "_" -f 2-)
port_rom_version=$(<  build/portrom/images/my_manifest/build.prop grep "ro.build.display.ota" | awk 'NR==1' | cut -d '=' -f 2 | cut -d "_" -f 2-)
green "ROM Version: BASEROM: [${base_rom_version}], PORTROM: [${port_rom_version}]"

# ColorOS version code

base_device_code=$(< build/baserom/images/my_manifest/build.prop grep "ro.oplus.version.my_manifest" | awk 'NR==1' | cut -d '=' -f 2 | cut -d "_" -f 1)
port_device_code=$(< build/portrom/images/my_manifest/build.prop grep "ro.oplus.version.my_manifest" | awk 'NR==1' | cut -d '=' -f 2 | cut -d "_" -f 1)

green "Device Code: BASEROM: [${base_device_code}], PORTROM: [${port_device_code}]"
# Codename
base_product_device=$(< build/baserom/images/my_manifest/build.prop grep "ro.product.device" |awk 'NR==1' |cut -d '=' -f 2)
port_product_device=$(< build/portrom/images/my_manifest/build.prop grep "ro.product.device" |awk 'NR==1' |cut -d '=' -f 2)
green "Product Device: BASEROM: [${base_product_device}], PORTROM: [${port_product_device}]"

base_product_name=$(< build/baserom/images/my_manifest/build.prop grep "ro.product.name" |awk 'NR==1' |cut -d '=' -f 2)
port_product_name=$(< build/portrom/images/my_manifest/build.prop grep "ro.product.name" |awk 'NR==1' |cut -d '=' -f 2)
green "Product Name: BASEROM: [${base_product_name}], PORTROM: [${port_product_name}]"

base_product_model=$(< build/baserom/images/my_manifest/build.prop grep "ro.product.model" |awk 'NR==1' |cut -d '=' -f 2)
port_product_model=$(< build/portrom/images/my_manifest/build.prop grep "ro.product.model" |awk 'NR==1' |cut -d '=' -f 2)
green "Product Model: BASEROM: [${base_product_model}], PORTROM: [${port_product_model}]"
if grep -q "ro.vendor.oplus.market.name" build/baserom/images/my_manifest/build.prop;then
    base_market_name=$(< build/baserom/images/my_manifest/build.prop grep "ro.vendor.oplus.market.name" |awk 'NR==1' |cut -d '=' -f 2)
else
    base_market_name=$(< build/portrom/images/odm/build.prop grep "ro.vendor.oplus.market.name" |awk 'NR==1' |cut -d '=' -f 2)
fi

port_market_name=$(grep -r --include="*.prop"  --exclude-dir="odm" "ro.vendor.oplus.market.name" build/portrom/images/ | head -n 1 | awk "NR==1" | cut -d "=" -f2)

green "Market Name: BASEROM: [${base_market_name}], PORTROM: [${port_market_name}]"

base_my_product_type=$(< build/baserom/images/my_product/build.prop grep "ro.oplus.image.my_product.type" |awk 'NR==1' |cut -d '=' -f 2)
port_my_product_type=$(< build/portrom/images/my_product/build.prop grep "ro.oplus.image.my_product.type" |awk 'NR==1' |cut -d '=' -f 2)

green "My_Product Type: BASEROM: [${base_my_product_type}], PORTROM: [${port_my_product_type}]"

target_display_id=$(< build/portrom/images/my_manifest/build.prop grep "ro.build.display.id=" |awk 'NR==1' |cut -d '=' -f 2 | sed "s/$port_device_code/$base_device_code/g")

target_display_id_show=$(< build/portrom/images/my_manifest/build.prop grep "ro.build.display.id.show" |awk 'NR==1' |cut -d '=' -f 2 | sed "s/$port_device_code/$base_device_code/g") 

base_vendor_brand=$(< build/baserom/images/my_manifest/build.prop grep "ro.product.vendor.brand" |awk 'NR==1' |cut -d '=' -f 2)
port_vendor_brand=$(< build/portrom/images/my_manifest/build.prop grep "ro.product.vendor.brand" |awk 'NR==1' |cut -d '=' -f 2)

base_product_first_api_level=$(< build/baserom/images/my_manifest/build.prop grep "ro.product.first_api_level" |awk 'NR==1' |cut -d '=' -f 2)
port_product_first_api_level=$(< build/portrom/images/my_manifest/build.prop grep "ro.product.first_api_level" |awk 'NR==1' |cut -d '=' -f 2)

base_device_family=$(< build/baserom/images/my_product/build.prop grep "ro.build.device_family" |awk 'NR==1' |cut -d '=' -f 2)
target_device_family=$(< build/portrom/images/my_product/build.prop grep "ro.build.device_family" |awk 'NR==1' |cut -d '=' -f 2)

# Security Patch Date
portrom_version_security_patch=$(< build/portrom/images/my_manifest/build.prop grep "ro.build.version.security_patch" |awk 'NR==1' |cut -d '=' -f 2 )
port_oplusrom_version=$(< build/portrom/images/my_product/build.prop grep "ro.build.version.oplusrom.confidential" |awk 'NR==1' |cut -d '=' -f 2 )

#regionmark=$(< build/portrom/images/my_bigball/etc/region/build.prop grep "ro.vendor.oplus.regionmark" |awk 'NR==1' |cut -d '=' -f 2)
regionmark=$(find build/portrom/images/ -name build.prop -exec grep -m1 "ro.vendor.oplus.regionmark=" {} \; -quit | cut -d '=' -f2)

base_regionmark=$(find build/baserom/images/ -name build.prop -exec grep -m1 "ro.vendor.oplus.regionmark=" {} \; -quit | cut -d '=' -f2)
if [ -z "$base_regionmark" ]; then
  base_regionmark=$(find build/baserom/images/ -name build.prop -exec grep -m1 "ro.oplus.image.my_region.type=" {} \; -quit | cut -d '=' -f2 | cut -d '_' -f1)
fi

vendor_cpu_abilist32=$(< build/portrom/images/vendor/build.prop grep "ro.vendor.product.cpu.abilist32" |awk 'NR==1' |cut -d '=' -f 2 )

base_area=$(grep -r --include="*.prop" --exclude-dir="odm" "ro.oplus.image.system_ext.area" build/baserom/images/ | head -n1 | cut -d "=" -f2 | tr -d '\r')
base_brand=$(grep -r --include="*.prop" --exclude-dir="odm" "ro.oplus.image.system_ext.brand" build/baserom/images/ | head -n1 | cut -d "=" -f2 | tr -d '\r')

baseIsColorOSCN=false
baseIsOOS=false
baseIsRealmeUI=false
if [[ "$base_area" == "domestic" && "$base_brand" != "realme" ]]; then
    baseIsColorOSCN=true
elif [[ "$base_brand" == "realme" ]];then
    baseIsRealmeUI=true
elif [[ "$base_area" == "gdpr" && "$base_brand" == "oneplus" ]]; then
    baseIsOOS=true
fi

port_area=$(grep -r --include="*.prop" --exclude-dir="odm" "ro.oplus.image.system_ext.area" build/portrom/images/ | head -n1 | cut -d "=" -f2 | tr -d '\r')
port_brand=$(grep -r --include="*.prop" --exclude-dir="odm" "ro.oplus.image.system_ext.brand" build/portrom/images/ | head -n1 | cut -d "=" -f2 | tr -d '\r')

portIsColorOSGlobal=false
portIsOOS=false
portIsColorOS=false
portIsRealmeUI=false

port_oplusrom_version=$(get_oplusrom_version)
# base_oplusrom_version is kept for reference but is no longer used for the
# OTA card display. The OTA card now shows port_oplusrom_version (e.g. 16.0.x)
# so the version matches the port ROM, not the base.
base_oplusrom_version=$(get_oplusrom_version baserom)
[[ -z "$port_oplusrom_version" ]] && base_oplusrom_version="$port_oplusrom_version"
port_oplusrom_confidential_version=$(< build/portrom/images/my_manifest/build.prop grep "ro.build.version.oplusrom.confidential" |awk 'NR==1' |cut -d '=' -f 2)


if [[ "$port_brand" == "realme" ]];then
    portIsRealmeUI=true
fi

if [[ "$port_area" == "gdpr" && "$port_brand" != "oneplus" ]]; then
    portIsColorOSGlobal=true
elif [[ "$port_area" == "gdpr" && "$port_brand" == "oneplus" ]]; then
    portIsOOS=true
else
    portIsColorOS=true
fi

# OPPO Find X9 Ultra port ROM, CN (PMA120) or global (CPH2841). Only this port
# gets the OnePlus red 1 clock: OnePlus ports have it natively, and nothing
# else has been tested with it. Read before any prop is rewritten to the base's.
portIsFindX9Ultra=false
if [[ "$port_brand" == "oppo" ]] && \
   { grep -rqsE --include="*.prop" --exclude-dir="odm" "^ro.vendor.oplus.market.name=.*Find X9 Ultra" build/portrom/images/ || \
     grep -qsE "^ro.product.(vendor.)?model=(CPH2841|PMA120)$" build/portrom/images/my_manifest/build.prop; }; then
    portIsFindX9Ultra=true
    green "PORTROM is an OPPO Find X9 Ultra build: the OnePlus red 1 clock will be enabled"
fi


if grep -q "ro.build.ab_update=true" build/portrom/images/vendor/build.prop;  then
    is_ab_device=true
else
    is_ab_device=false

fi

# The 32-bit RUNTIME and the 32-bit ZYGOTE are two different things and must be
# controlled separately. Conflating them cost a full debugging cycle.
#
# PORT_ENABLE_32BIT ships the 32-bit runtime: /system/bin/linker and the
# /system/lib libraries. This is NOT optional on a base device whose vendor has
# 32-bit HALs. lahaina's audio HAL is one:
#   /vendor/bin/hw/android.hardware.audio.service -> ELF class 01 (32-bit),
#   interpreter /system/bin/linker
# Without the runtime it cannot even exec ("No such file or directory" on a file
# that exists), android.hardware.audio@6.0::IDevicesFactory never registers,
# audioserver crash-loops, AudioService blocks system_server's main thread
# inside AudioSystem::setParameters, and Watchdog reboots the device roughly
# every 90s. Leave this on unless the vendor is verified 64-bit-only.
PORT_ENABLE_32BIT=${PORT_ENABLE_32BIT:-true}

# PORT_ENABLE_32BIT_ZYGOTE is what actually starts a 32-bit zygote, and it stays
# OFF because the app-side closure is not complete:
#   CANNOT LINK EXECUTABLE "/system/bin/app_process32":
#     library "liboplusplugin.so" not found
# liboplusplugin.so is not present anywhere on the donor system.img. With this
# off, ro.zygote is forced to zygote64 below even though app_process32 exists on
# disk, so the vendor's 32-bit HALs get their linker while no 32-bit zygote ever
# starts. That combination is the one that boots. Cost: no 32-bit app support.
PORT_ENABLE_32BIT_ZYGOTE=${PORT_ENABLE_32BIT_ZYGOTE:-false}

# SELinux enforcement for the vendor_boot that ships in the OTA. The port's
# policy has never been audited against this base device's vendor, and the only
# build that has ever reached the home screen did it with permissive set here.
# Enforcing turns every unreviewed denial into a hard failure, so default to the
# configuration that is known to boot and flip this once denials are triaged.
PORT_SELINUX_PERMISSIVE=${PORT_SELINUX_PERMISSIVE:-true}

# The base device's own vendor dictates the zygote config (lahaina and friends
# ship ro.zygote=zygote64_32). A 64bit-only portrom has no init.zygote64_32.rc,
# so init's "import init.${ro.zygote}.rc" resolves to nothing, no zygote is ever
# defined, and the device hangs forever on the boot animation. Restore the
# 32-bit runtime so the vendor's request can actually be served.
if [[ "$PORT_ENABLE_32BIT" == "true" && ! -f build/portrom/images/system/system/bin/app_process32 && -n "$vendor_cpu_abilist32" ]]; then
    blue "64bit only portrom detected"
    # The zip ships system/apex (runtime, ART, i18n, ...) and system/lib from a
    # donor ROM of ONE Android version, so it must match the portrom's version.
    # Putting the A16 runtime APEX on an A17 system hangs at the splash logo:
    # its linkerconfig wants fmt::v11 but A17 libbase exports fmt::v12, so no
    # ld.config is generated and logd/vold/keystore2 exit 1 forever.
    # 32bit-compatibility-a16.zip = OnePlus Open A16. A17 needs its own zip.
    compat32_zip="devices/common/32bit-compatibility-a${port_android_version%%.*}.zip"
    if [[ -f ${compat32_zip} ]];then
        blue "Using ${compat32_zip} for Android ${port_android_version}"
        unzip -o ${compat32_zip} -d build/portrom/images/ > /dev/null || error "Failed to extract ${compat32_zip}"
        # the zip ships the compressed ART apex; leaving an uncompressed one
        # beside it gives apexd two copies of the same module
        rm -f build/portrom/images/system/system/apex/com.google.android.art.apex
        # contextpatch.py guesses labels from siblings; these two are too
        # important to guess. A mislabelled app_process32 means zygote_secondary
        # is denied exec and the 32-bit zygote never comes up.
        # contextpatch.py only ADDS entries it does not already have, so pinning
        # the correct label here is what stops it guessing. Verified against a
        # system.img that actually booted: without these two it labels
        # init.zygote64_32.rc as vendor_configs_file and framework/arm as
        # vendor_file, and the device dies on the boot animation - init cannot
        # use the rc, so "import init.${ro.zygote}.rc" defines no zygote at all,
        # and ART cannot read the 32-bit boot image.
        system_file_contexts="build/portrom/images/config/system_file_contexts"
        if [[ -f ${system_file_contexts} ]];then
            pin_context(){
                # $1 = escaped path as it appears in file_contexts, $2 = label
                if grep -q "^$1 " ${system_file_contexts};then
                    sed -i "s@^$1 .*@$1 $2@" ${system_file_contexts}
                else
                    echo "$1 $2" >> ${system_file_contexts}
                fi
            }
            pin_context '/system/system/bin/app_process32' 'u:object_r:zygote_exec:s0'
            pin_context '/system/system/bin/linker' 'u:object_r:system_linker_exec:s0'
            pin_context '/system/system/etc/init/hw/init\.zygote64_32\.rc' 'u:object_r:system_file:s0'
            pin_context '/system/system/framework/arm' 'u:object_r:system_file:s0'
        fi
        # A 64bit-only portrom ships ro.system.product.cpu.abilist32= (empty),
        # which is true of the donor but a lie once we inject a 32-bit runtime
        # and the vendor's ro.zygote=zygote64_32 starts a 32-bit zygote. The
        # framework reads these to build Build.SUPPORTED_32_BIT_ABIS, so
        # PackageManager resolves instruction sets against an empty 32-bit ABI
        # list while a 32-bit zygote is live. Mirror what the vendor declares -
        # the same values a natively 64_32 baserom carries in system/build.prop.
        vendor_cpu_abilist=$(< build/portrom/images/vendor/build.prop grep "^ro.vendor.product.cpu.abilist=" |awk 'NR==1' |cut -d '=' -f 2 |tr -d '\r')
        system_build_prop="build/portrom/images/system/system/build.prop"
        # Only advertise a 32-bit ABI when a 32-bit zygote is actually running.
        # Declaring it with the zygote off makes PackageManager resolve apps to an
        # instruction set nothing can execute.
        if [[ "$PORT_ENABLE_32BIT_ZYGOTE" == "true" && -n "$vendor_cpu_abilist32" && -f ${system_build_prop} ]];then
            blue "Declaring 32-bit ABI support in system/build.prop"
            sed -i "s@^ro.system.product.cpu.abilist=.*@ro.system.product.cpu.abilist=${vendor_cpu_abilist}@" ${system_build_prop}
            sed -i "s@^ro.system.product.cpu.abilist32=.*@ro.system.product.cpu.abilist32=${vendor_cpu_abilist32}@" ${system_build_prop}
        fi
        green "Injected 32-bit runtime into portrom"
    else
        yellow "${compat32_zip} not found (no 32-bit runtime for Android ${port_android_version}), skipping 32-bit injection"
    fi
fi

# mediaserverwrapper execs /system/bin/mediaserver64 when this is set. Without
# it mediaserver.zygote64_32.rc points "media32" at /system/bin/mediaserver32,
# which a 64bit-only portrom does not ship, and system_server dies with it.
if [[ ! -f build/portrom/images/system/system/bin/mediaserver32 && -f build/portrom/images/system/system/bin/mediaserver64 ]];then
    blue "Forcing 64-bit mediaserver"
    sed -i "/^ro.mediaserver.64b.enable=/d" build/portrom/images/vendor/default.prop
    echo "ro.mediaserver.64b.enable=true" >> build/portrom/images/vendor/default.prop
    # No rc edit is needed. mediaserverwrapper is the "media" service and it
    # execs /system/bin/mediaserver64 directly off this prop - the media32 /
    # media64 service definitions in mediaserver.${ro.zygote}.rc are "disabled"
    # and nothing anywhere starts them by name (verified: zero references across
    # every rc in the tree). Renaming them was a no-op and was removed.
fi

# com.android.se registers android.se.omapi.ISecureElementService with VINTF
# stability, and servicemanager refuses addService for an interface that no
# VINTF manifest declares. The portrom ships SecureElement.apk and a device
# compatibility matrix that requires the interface, but not the manifest
# fragment AOSP installs alongside the apk, so the app dies with
#   java.lang.IllegalArgumentException: VINTF declaration error
# on every start and is respawned forever - 2268 crashes in the first 68
# minutes of the first build that booted. Ship the fragment.
if [[ -f build/portrom/images/system_ext/app/SecureElement/SecureElement.apk ]];then
    se_declared=$(grep -rls "android\.se\.omapi" \
        build/portrom/images/system/system/etc/vintf \
        build/portrom/images/system_ext/etc/vintf \
        build/portrom/images/product/etc/vintf \
        build/portrom/images/vendor/etc/vintf \
        build/portrom/images/odm/etc/vintf 2>/dev/null | grep -v compatibility_matrix)
    if [[ -z "$se_declared" ]];then
        blue "Declaring android.se.omapi in the system_ext VINTF manifest"
        mkdir -p build/portrom/images/system_ext/etc/vintf/manifest
        cat > build/portrom/images/system_ext/etc/vintf/manifest/android.se.omapi.xml <<"EOF"
<manifest version="1.0" type="framework">
    <hal format="aidl">
        <name>android.se.omapi</name>
        <fqname>ISecureElementService/default</fqname>
    </hal>
</manifest>
EOF
        # fspatch/contextpatch only add entries they are missing, and contextpatch
        # guesses. Pin both so a file servicemanager must read cannot end up with
        # a guessed label.
        se_fs_config="build/portrom/images/config/system_ext_fs_config"
        se_file_contexts="build/portrom/images/config/system_ext_file_contexts"
        if [[ -f ${se_fs_config} ]] && ! grep -qF "system_ext/etc/vintf/manifest/android.se.omapi.xml" ${se_fs_config};then
            echo "system_ext/etc/vintf/manifest/android.se.omapi.xml 0 0 0644" >> ${se_fs_config}
        fi
        if [[ -f ${se_file_contexts} ]] && ! grep -qF "android\.se\.omapi" ${se_file_contexts};then
            echo "/system_ext/etc/vintf/manifest/android\.se\.omapi\.xml u:object_r:system_file:s0" >> ${se_file_contexts}
        fi
    fi
fi

# Whatever ro.zygote the vendor asks for, the matching init rc has to exist or
# nothing starts. Degrade to a config the portrom can actually serve instead of
# shipping an image that dies on the boot animation.
zygote_mode=$(cat build/portrom/images/vendor/*.prop 2>/dev/null | grep -m1 "^ro.zygote=" | cut -d '=' -f 2 | tr -d '\r')
zygote_fallback=""
if [[ -n "$zygote_mode" && ! -f build/portrom/images/system/system/etc/init/hw/init.${zygote_mode}.rc ]];then
    zygote_fallback="portrom has no init.${zygote_mode}.rc"
elif [[ "$zygote_mode" == *_32 && ! -f build/portrom/images/system/system/bin/app_process32 ]];then
    # an init.zygote64_32.rc pointing at a missing app_process32 is the same
    # trap as media32 pointing at a missing mediaserver32
    zygote_fallback="portrom has no app_process32 to serve ${zygote_mode}"
fi
if [[ -n "$zygote_fallback" ]];then
    yellow "${zygote_fallback}, falling back to ro.zygote=zygote64"
    for prop_file in $(grep -rl "^ro.zygote=" build/portrom/images/vendor/ 2>/dev/null);do
        sed -i "s/^ro.zygote=.*/ro.zygote=zygote64/" ${prop_file}
    done
fi

# The fallback above only fires when the rc or app_process32 is MISSING. Once
# the 32-bit runtime is injected both exist, so the vendor's ro.zygote=zygote64_32
# would survive and start a 32-bit zygote that cannot link. Force it down here:
# the runtime stays on disk for the vendor's 32-bit HALs, the zygote does not run.
if [[ "$PORT_ENABLE_32BIT_ZYGOTE" != "true" ]];then
    for prop_file in $(grep -rl "^ro.zygote=zygote64_32" build/portrom/images/vendor/ 2>/dev/null);do
        yellow "32-bit zygote disabled, forcing ro.zygote=zygote64 in $(basename ${prop_file})"
        sed -i "s/^ro.zygote=.*/ro.zygote=zygote64/" ${prop_file}
    done
fi

# With only a 64-bit zygote, nothing may advertise 32-bit ABIs. A portrom that
# ships 32-bit natively (e.g. CN COS17 PYB110) keeps abilist32 filled in, so
# Build.SUPPORTED_32_BIT_ABIS is non-empty and system_server tries to tell the
# missing zygote_secondary about boot_completed:
#   RuntimeException: Failed to inform zygote of boot_completed
#   ... attemptConnectionToSecondaryZygote ... No such file or directory
# and the framework restarts forever. The 32-bit libraries stay on disk for
# the vendor's 32-bit HALs; only the advertised app ABIs change.
if [[ "$PORT_ENABLE_32BIT_ZYGOTE" != "true" ]];then
    for prop_file in $(grep -rlE "^ro\.([a-z_]+\.)?product\.cpu\.abilist(32|64)?=" build/portrom/images/ --include="*.prop" 2>/dev/null);do
        sed -i -E \
            -e 's/^(ro\.([a-z_]+\.)?product\.cpu\.abilist)=.*/\1=arm64-v8a/' \
            -e 's/^(ro\.([a-z_]+\.)?product\.cpu\.abilist32)=.*/\1=/' \
            -e 's/^(ro\.([a-z_]+\.)?product\.cpu\.abilist64)=.*/\1=arm64-v8a/' \
            ${prop_file}
    done
    if grep -rqsE "^ro\.([a-z_]+\.)?product\.cpu\.abilist32=.+" build/portrom/images/ --include="*.prop";then
        error "A 32-bit ABI is still advertised with the 32-bit zygote off"
        exit 1
    fi
    green "64-bit zygote only: 32-bit app ABIs no longer advertised"
fi

if [[ -f devices/${base_product_device}/config ]];then
   source devices/${base_product_device}/config
fi
#rm -rf build/portrom/images/my_manifest
#cp -rf build/baserom/images/my_manifest build/portrom/images/
#cp -rf build/baserom/images/config/my_manifest_* build/portrom/images/config/
sed -i "s/ro.build.display.id=.*/ro.build.display.id=${target_display_id}/g" build/portrom/images/my_manifest/build.prop
sed -i "s/ro.product.first_api_level=.*/ro.product.first_api_level=${base_product_first_api_level}/g" build/portrom/images/my_manifest/build.prop


if  ! grep -q  "ro.build.display.id.show" build/portrom/images/my_manifest/build.prop ;then
    echo "ro.build.display.id.show=$target_display_id_show" >> build/portrom/images/my_manifest/build.prop
else
    sed -i "s/ro.build.display.id.show=.*/ro.build.display.id.show=${target_display_id_show}/g" build/portrom/images/my_manifest/build.prop
fi
sed -i '/ro.build.version.release=/d' build/portrom/images/my_manifest/build.prop
sed -i "s/ro.vendor.oplus.market.name=.*/ro.vendor.oplus.market.name=${base_market_name}/g" build/portrom/images/my_manifest/build.prop
sed -i "s/ro.vendor.oplus.market.enname=.*/ro.vendor.oplus.market.enname=${base_market_name}/g" build/portrom/images/my_manifest/build.prop


sed -i '/ro.oplus.watermark.betaversiononly.enable=/d' build/portrom/images/my_manifest/build.prop


BASE_PROP="build/baserom/images/my_manifest/build.prop"
PORT_PROP="build/portrom/images/my_manifest/build.prop"

KEYS="\.name= \.model= \.manufacturer= \.device= \.brand= \.my_product.type="

for k in $KEYS; do
    grep "$k" "$BASE_PROP" | while IFS='=' read -r key value; do
        if [[ "$key" == "ro.product.vendor.brand" ]]; then
            # Special case: always write OPPO
            sed -i "s|^$key=.*|$key=OPPO|" "$PORT_PROP" 
        elif grep -q "^$key=" "$PORT_PROP"; then
            sed -i "s|^$key=.*|$key=$value|" "$PORT_PROP"
        fi
    done
done
# OOS 16 mixed port
if [[ -n $vendor_cpu_abilist32 ]] ;then
    sed -i "/ro.zygote=zygote64/d" build/portrom/images/my_manifest/build.prop
fi
# Other devices might not have default.prop
for prop_file in $(find build/portrom/images/vendor/ -name "*.prop"); do
    vndk_version=$(< "$prop_file" grep "ro.vndk.version" | awk "NR==1" | cut -d '=' -f 2)
    if [ -n "$vndk_version" ]; then
        yellow "ro.vndk.version found in $prop_file: $vndk_version"
        break  
    fi
done
base_vndk=$(find build/baserom/images/system_ext/apex -type f -name "com.android.vndk.v${vndk_version}.apex")
port_vndk=$(find build/portrom/images/system_ext/apex -type f -name "com.android.vndk.v${vndk_version}.apex")

if [ ! -f "${port_vndk}" ]; then
    yellow "target apex is missing, copying from baserom"
    cp -rf "${base_vndk}" "build/portrom/images/system_ext/apex/"
fi
for prop in $(find build/portrom/images -name "build.prop");do 
    sed -i "s/ro.build.version.security_patch=.*/ro.build.version.security_patch=${portrom_version_security_patch}/g" $prop
done

# Property policy and the GoogleExtShared library are installed before
# framework/APK surgery so they are part of the tree that later gets repacked.
install_property_compat_policy || exit 1
ensure_android_ext_shared_library || exit 1

old_face_unlock_app=$(find build/baserom/images/my_product -name "OPFaceUnlock.apk")
if [[ -f build/${app_patch_folder}/patched/services.jar ]];then
    blue "Copying already processed services.jar"
    cp -rfv build/${app_patch_folder}/patched/services.jar build/portrom/images/system/system/framework/services.jar
elif [[ -f build/portrom/images/system/system/framework/services.jar ]];then 
    if [[ ! -d tmp ]];then
        mkdir -p tmp/
    fi

    mkdir -p tmp/services/
    cp -rf build/portrom/images/system/system/framework/services.jar tmp/services.jar
    framework_res=$(find build/portrom/images/ -type f -name "framework-res.apk")
    extra_args=""

    if [[ -f $framework_res ]];then
        extra_args="-framework $framework_res"
    fi

    java -jar bin/apktool/APKEditor.jar d -f -i tmp/services.jar -o tmp/services


    smalis=("ScanPackageUtils")
    methods=("--assertMinSignatureSchemeIsValid")

    for (( i=0; i<${#smalis[@]}; i++ )); do
        smali="${smalis[i]}"
        method="${methods[i]}"
        
        target_file=$(find tmp/services -type f -name "${smali}.smali")
        echo "smali is $smali"
        echo "target_file is $target_file"
        
        if [[ -f $target_file ]]; then
            for single_method in $method; do
                python3 bin/patchmethod.py $target_file $single_method && echo "${target_file} patched successfully"
            done
        fi
    done

    target_method='getMinimumSignatureSchemeVersionForTargetSdk' 
    old_smali_dir=""
    declare -a smali_dirs

    while read -r smali_file; do
        smali_dir=$(echo "$smali_file" | cut -d "/" -f 3)

        if [[ $smali_dir != $old_smali_dir ]]; then
            smali_dirs+=("$smali_dir")
        fi

        method_line=$(grep -n "$target_method" "$smali_file" | cut -d ':' -f 1)
        register_number=$(tail -n +"$method_line" "$smali_file" | grep -m 1 "move-result" | tr -dc '0-9')
        move_result_end_line=$(awk -v ML=$method_line 'NR>=ML && /move-result /{print NR; exit}' "$smali_file")
        original_line_number=$method_line
        replace_with_command="const/4 v${register_number}, 0x0"
        { sed -i "${original_line_number},${move_result_end_line}d" "$smali_file" && sed -i "${original_line_number}i\\${replace_with_command}" "$smali_file"; } && blue "${smali_file} patched"
        old_smali_dir=$smali_dir
    done < <(find tmp/services/smali/*/com/android/server/pm/ tmp/services/smali/*/com/android/server/pm/pkg/parsing/ -maxdepth 1 -type f -name "*.smali" -exec grep -H "$target_method" {} \; | cut -d ':' -f 1)

    ALLOW_NON_PRELOADS_SYSTEM_SHAREDUIDS='ALLOW_NON_PRELOADS_SYSTEM_SHAREDUIDS' 

    find tmp/services/ -type f -name "ReconcilePackageUtils.smali" | while read smali_file; do
        match_line=$(grep -n "sput-boolean .*${ALLOW_NON_PRELOADS_SYSTEM_SHAREDUIDS}" "$smali_file" | head -n 1)

        if [[ -n "$match_line" ]]; then
            line_number=$(echo "$match_line" | cut -d ':' -f 1)
            reg=$(echo "$match_line" | sed -n 's/.*sput-boolean \([^,]*\),.*/\1/p')

            echo "Found in $smali_file at line $line_number using register $reg"

            # Insert const/4 vX, 0x1 before the line
            sed -i "${line_number}i\    const/4 $reg, 0x1" "$smali_file"
            echo "→ Patched successfully in $smali_file"
        else
            echo "× Not found in $smali_file"
        fi
    done

    java -jar bin/apktool/APKEditor.jar b -f -i tmp/services -o build/${app_patch_folder}/patched/services.jar 
    cp -rfv build/${app_patch_folder}/patched/services.jar build/portrom/images/system/system/framework/services.jar

fi

if [[ -f build/${app_patch_folder}/patched/framework.jar ]];then
    blue "Copying already processed framework.jar"
    cp -rfv build/${app_patch_folder}/patched/framework.jar build/portrom/images/system/system/framework/framework.jar
else
    cp -rf build/portrom/images/system/system/framework/framework.jar tmp/framework.jar
    if [[ -f devices/common/0001-core-framework-Introduce-OplusPropsHookUtils-V6.patch ]]; then
        java -jar bin/apktool/APKEditor.jar d -f -i tmp/framework.jar -o tmp/framework -no-dex-debug
        pushd tmp/framework 
        [[ -d .git ]] && rm -rf .git  
        git init
        git config user.name "patchuser"
        git config user.email "patchuser@example.com"
        git add . > /dev/null 2>&1
        git commit -m "Initial smali source" > /dev/null 2>&1
        echo "🔧 Applying patch file 0001-core-framework-Introduce-OplusPropsHookUtils-V6.patch ..."
        git apply ${work_dir}/devices/common/0001-core-framework-Introduce-OplusPropsHookUtils-V6.patch && echo "✅ Patch applied successfully" || echo "❌ Patch application failed"

        popd
        java -jar bin/apktool/APKEditor.jar b -f -i tmp/framework -o build/${app_patch_folder}/patched/framework.jar 
        cp -rfv build/${app_patch_folder}/patched/framework.jar build/portrom/images/system/system/framework/framework.jar
    else
        echo "⚠️ 0001-core-framework-Introduce-OplusPropsHookUtils-V6.patch does not exist, skipping patch application"
    fi
fi
# Kaorios Toolbox. Vendored under devices/common/prebuilt/KaoriosToolbox (V2.0.4)
# rather than fetched at build time: the old block pulled V1.0.9 and ran its
# Toolbox-patcher/scripts/patcher.sh, a host script the project deleted when it
# moved framework patching into the on-device KaoriosPatcher app. It was also
# gated to OOS only, so it never ran on a ColorOS port.
#
# The framework attestation hook is left to the app's own on-device patcher: it
# finds the injection points live and re-dexopts locally, so there is no stale
# boot image and no permanent perf/battery cost. This block just makes the app,
# its permissions and its enablement props present on first boot; the hook dex is
# staged beside the app for the patcher to pick up.
if [[ ${portIsOOS} == true || ${portIsColorOSGlobal} == true ]];then
    KAORIOS_SRC=devices/common/prebuilt/KaoriosToolbox
    if [[ -d ${KAORIOS_SRC} ]];then
        blue "Implement Kaorios Toolbox ($(cut -d= -f2 ${KAORIOS_SRC}/VERSION | head -n1))"
        KAORIOS_APPDIR=build/portrom/images/system_ext/priv-app/KaoriosToolbox
        mkdir -p ${KAORIOS_APPDIR}/lib
        cp -f ${KAORIOS_SRC}/app/KaoriosToolbox.apk ${KAORIOS_APPDIR}/
        cp -rf ${KAORIOS_SRC}/app/lib/* ${KAORIOS_APPDIR}/lib/
        cp -f ${KAORIOS_SRC}/kaorios_hook.dex ${KAORIOS_APPDIR}/kaorios_hook.dex
        cp -f ${KAORIOS_SRC}/privapp_whitelist_com.kousei.kaorios.xml \
              build/portrom/images/system_ext/etc/permissions/
        find ${KAORIOS_APPDIR} -type d -exec chmod 755 {} \;
        find ${KAORIOS_APPDIR} -type f -exec chmod 644 {} \;
        chmod 644 build/portrom/images/system_ext/etc/permissions/privapp_whitelist_com.kousei.kaorios.xml

        # persist.sys.kaorios enables the app; ro.control_privapp_permissions=
        # (empty) stops a strict priv-app permission check from killing it on
        # first boot. Neither is a spoof - the app owns its own spoofing.
        add_prop_v2 "persist.sys.kaorios" "kousei"
        if ! grep -q "^ro.control_privapp_permissions=" build/portrom/images/system/system/build.prop;then
            echo "ro.control_privapp_permissions=" >> build/portrom/images/system/system/build.prop
        fi

        # Patch framework.jar and services.jar with the Kaorios driver hooks.
        # This is what makes the app recognise the framework on first boot —
        # without it, the app shows "framework not found" and the on-device
        # patcher has nothing to hook into.
        if [[ -f devices/common/prebuilt/KaoriosToolbox/patch_framework.sh ]];then
            bash devices/common/prebuilt/KaoriosToolbox/patch_framework.sh || {
                yellow "Kaorios framework patching failed — the app will show 'framework not found'"
                yellow "You can still run the on-device patcher manually after first boot"
            }
        fi
    else
        yellow "Kaorios Toolbox: ${KAORIOS_SRC} not found, skipping"
    fi
fi

targetOplusService=$(find build/portrom/images/ -name "oplus-services.jar")
if [[ -f build/${app_patch_folder}/patched/oplus-services.jar ]];then
    blue "Copying already processed oplus-services.jar"
    cp -rfv build/${app_patch_folder}/patched/oplus-services.jar $targetOplusService

elif [[ -f $targetOplusService ]];then
    blue "Removing GSM Restriction"
    cp -rf $targetOplusService tmp/$(basename $targetOplusService).bak
    java -jar bin/apktool/APKEditor.jar d -f -i $targetOplusService -o tmp/OplusService
    targetSmali=$(find tmp -type f -name "OplusBgSceneManager.smali")
    python3 bin/patchmethod.py $targetSmali "-isGmsRestricted"
    if [[ $regionmark == "CN" ]];then
        # CN notification delay: OplusAppStartupManager.isAllowStartFromService
        # refuses service starts/binds coming from GMS while google_restric_info
        # is on (and when the GCM bind-service restrict switch is on). FCM has to
        # bind the receiving app's messaging service, so pushes wait until the app
        # wakes up by itself. Both checks return java.lang.Boolean, not Z.
        targetSmali=$(find tmp/OplusService -type f -name 'OplusAppStartupManager$OplusStartupStrategy.smali' | head -1)
        if [[ -f "$targetSmali" ]];then
            python3 - "$targetSmali" <<'PYEOF'
import re, sys
p = sys.argv[1]; s = open(p).read()
for name, sig in (("isGoogleRestricInfoOn", r"\(I\)"), ("isGcmBindServiceRestrictSwitchOn", r"\(\)")):
    pat = r"(\.method private " + name + sig + r"Ljava/lang/Boolean;\n).*?(\.end method)"
    s, n = re.subn(pat, lambda m: m.group(1) + "    .locals 1\n    sget-object v0, Ljava/lang/Boolean;->FALSE:Ljava/lang/Boolean;\n    return-object v0\n" + m.group(2), s, flags=re.S)
    print(f"{name}: {'patched' if n else 'NOT FOUND'}")
open(p, "w").write(s)
PYEOF
        else
            yellow "OplusAppStartupManager\$OplusStartupStrategy.smali not found, CN GMS push restriction left in place"
        fi
    fi
    java -jar bin/apktool/APKEditor.jar b -f -i tmp/OplusService -o build/${app_patch_folder}/patched/oplus-services.jar
    cp -rfv build/${app_patch_folder}/patched/oplus-services.jar $targetOplusService

fi

if [[ ${base_device_family} == "OPSM8250" ]] || [[ ${base_device_family} == "OPSM8350" ]]; then
    blue "COS15/OOS15: Fix Face Unlock for SM8250/8350"
    #pushd tmp/services
    #patch -p1 < ${work_dir}/devices/${base_product_device}/0001-face-unlock-fix-for-op8t.patch
    #popd
    if [[ -f devices/common/face_unlock_fix_common.zip ]];then
        rm -rf build/portrom/images/vendor/overlay/*
        unzip -o devices/common/face_unlock_fix_common.zip -d ${work_dir}/build/portrom/images/
        
    fi
    
    if [[ -f $old_face_unlock_app ]]; then
        unzip -o ${work_dir}/devices/${base_product_device}/face_unlock_fix.zip -d ${work_dir}/build/portrom/images/
        rm -rf build/portrom/images/odm/lib/vendor.oneplus.faceunlock.hal@1.0.so
        rm -rf build/portrom/images/odm/bin/hw/vendor.oneplus.faceunlock.hal@1.0-service
        rm -rf build/portrom/images/odm/lib/vendor.oneplus.faceunlock.hal-V1-ndk_platform.so
        rm -rf build/portrom/images/odm/etc/vintf/manifest/manifest_opfaceunlock.xml
        rm -rf build/portrom/images/odm/etc/init/vendor.oneplus.faceunlock.hal@1.0-service.rc
        rm -rf build/portrom/images/odm/lib64/vendor.oneplus.faceunlock.hal@1.0.so
        rm -rf build/portrom/images/odm/lib64/vendor.oneplus.faceunlock.hal-V1-ndk_platform.so


    fi
fi

if [[ ${base_android_version} == 13 ]] && [[ ${port_android_version} == 14 ]];then
    if [[ -f devices/common/a13_base_fix.zip ]];then
        unzip -o devices/common/a13_base_fix.zip -d ${work_dir}/build/portrom/images/
        rm -rfv build/portrom/images/odm/bin/hw/vendor.oplus.hardware.charger@1.0-service \
            build/portrom/images/odm/bin/hw/vendor.oplus.hardware.wifi@1.1-service \
            build/portrom/images/odm/etc/init/vendor.oplus.hardware.charger@1.0-service.rc \
            build/portrom/images/odm/etc/init/vendor.oplus.hardware.felica@1.0-service.rc \
            build/portrom/images/odm/etc/init/vendor.oplus.hardware.midas@1.0-service.rc \
            build/portrom/images/odm/etc/init/vendor.oplus.hardware.wifi@1.1-service-qcom.rc \
            build/portrom/images/odm/etc/vintf/manifest/manifest_oplus_charger.xml \
            build/portrom/images/odm/etc/vintf/manifest/manifest_oplus_felica.xml \
            build/portrom/images/odm/etc/vintf/manifest/manifest_oplus_midas.xml \
            build/portrom/images/odm/etc/vintf/manifest/oplus_wifi_service_device.xml \
            build/portrom/images/odm/framework/vendor.oplus.hardware.wifi-V1.1-java.jar \
            build/portrom/images/odm/lib64/vendor.oplus.hardware.felica@1.0-impl.so \
            build/portrom/images/odm/lib64/vendor.oplus.hardware.felica@1.0.so \
            build/portrom/images/odm/lib64/vendor.oplus.hardware.wifi@1.1.so \
            build/portrom/images/odm/overlay/CarrierConfigOverlay.*.apk
    fi
fi

if [[  ${port_android_version} -ge 15 ]]; then
    if [[ ${base_device_family} == "OPSM8250" ]] && [[ ${base_android_version} != 13 ]];then
        unzip -o devices/common/ril_fix_sm8250.zip -d ${work_dir}/build/portrom/images/
        rm -rf build/portrom/images/odm/lib/libmindroid-app.so \
            build/portrom/images/odm/lib64/vendor.oplus.hardware.subsys_radio-V1-ndk_platform.so \
            build/portrom/images/odm/lib64/vendor.oplus.hardware.subsys-V1-ndk_platform.so
    elif [[ ${base_device_family} == "OPSM8350" ]];then
        unzip -o devices/common/ril_fix_sm8350.zip -d ${work_dir}/build/portrom/images/
        rm -rf build/portrom/images/odm/lib/libmindroid-app.so \
            build/portrom/images/odm/lib/libmindroid-framework.so \
            build/portrom/images/odm/lib/vendor.oplus.hardware.subsys_radio-V1-ndk_platform.so \
            build/portrom/images/odm/lib/vendor.oplus.hardware.subsys-V1-ndk_platform.so \
            build/portrom/images/odm/lib64/vendor.oplus.hardware.subsys_radio-V1-ndk_platform.so \
            build/portrom/images/odm/lib64/vendor.oplus.hardware.subsys-V1-ndk_platform.so
        # ColorOS 17's subsystem client (system_ext vendor-subsystem-service.jar)
        # speaks the newer ISubsysRadio V1 / ISubsys V5 interfaces. Against the
        # A15/A16 V4/V3 subsys_daemon above its calls land on the wrong methods:
        # subsys_daemon segfaults in a different *Response() every time
        # (enableATCIPortResponse, setImsRtpThresholdResponse,
        # getDeviceLockStatusResponse) with a null callback, CommService is never
        # available to qcrild, RADIO_POWER on never answers and the phone stays on
        # "No services". Use the V1/V5 stack the 8T ColorOS 17 port ships.
        if [[ ${port_android_version} -ge 17 && -f devices/common/ril_fix_A17_SM8350.zip ]];then
            blue "Fixing RIL for Android 17 (subsys_radio V1 / subsys V5)"
            unzip -o devices/common/ril_fix_A17_SM8350.zip -d ${work_dir}/build/portrom/images/
            # That stack is built against a newer libc++ than the Android 11
            # vendor's VNDK v30 one (no basic_ostringstream/ifstream vtables etc.):
            # subsys_daemon dies with "CANNOT LINK EXECUTABLE" every ~2.5 s, init
            # restarts it forever and com.oplus.subsys polls the three missing
            # ISubsys/ISubsysRadio services once a second -- a constant battery
            # drain. Give the stack the port's own libc++ as /odm/lib64/libcxx.so
            # (same-length rename); every other vendor process keeps VNDK v30.
            ril_cxx_src=build/portrom/images/system/system/lib64/libc++.so
            if [[ -f ${ril_cxx_src} ]];then
                cp -f ${ril_cxx_src} build/portrom/images/odm/lib64/libcxx.so
                ril_cxx_elfs=(build/portrom/images/odm/lib64/libcxx.so)
                while read -r ril_entry;do
                    [[ -f build/portrom/images/${ril_entry} ]] && ril_cxx_elfs+=(build/portrom/images/${ril_entry})
                done < <(unzip -Z1 devices/common/ril_fix_A17_SM8350.zip | grep -E '(\.so|/bin/hw/[^/]+)$')
                python3 bin/patch_elf_needed.py libc++.so libcxx.so "${ril_cxx_elfs[@]}" || { error "Failed to give the A17 RIL stack its libc++"; exit 1; }
                green "A17 RIL stack links its own libc++ -- subsys_daemon starts instead of crash-looping"
                unset ril_cxx_src ril_cxx_elfs ril_entry
            else
                yellow "No system libc++.so to give the A17 RIL stack; subsys_daemon will not link on a VNDK v30 vendor"
            fi
            sed -i '/subsys_interface.subsys_radio<\/name>/{n;s|<version>4</version>|<version>1</version>|}' \
                build/portrom/images/odm/etc/vintf/network_manifest_dsds.xml \
                build/portrom/images/odm/etc/vintf/network_manifest_ssss.xml \
                build/portrom/images/odm/etc/vintf/telephony_manifest_dsds.xml \
                build/portrom/images/odm/etc/vintf/telephony_manifest_ssss.xml
            sed -i '/subsys_interface.subsys<\/name>/{n;s|<version>3</version>|<version>5</version>|}' \
                build/portrom/images/odm/etc/vintf/manifest/device_manifest_subsys.xml
        fi
        blue "Fixing AOD"
    unzip -o devices/common/aod_fix_sm8350.zip -d ${work_dir}/build/portrom/images/
    fi

    if [[ ${base_android_version} == 14 ]]; then
        charger_v3=$(find build/portrom/images/odm/bin/hw/ -type f -name "vendor.oplus.hardware.charger-V3-service")
        if [[ -f $charger_v3 ]];then
        unzip -o devices/common/charger-v6-update.zip -d ${work_dir}/build/portrom/images/
        rm -rf build/portrom/images/odm/bin/hw/vendor.oplus.hardware.charger-V3-service \
            build/portrom/images/odm/etc/init/vendor.oplus.hardware.charger-V3-service.rc \
            build/portrom/images/odm/lib/vendor.oplus.hardware.charger-V3-ndk_platform.so \
            build/portrom/images/odm/lib64/vendor.oplus.hardware.charger-V3-ndk_platform.so
        fi
    elif [[ ${base_android_version} == 13 ]];then
        #Ril Fix
        unzip -o devices/common/ril_fix_a13_to_a15.zip -d ${work_dir}/build/portrom/images/
        #Ril Fix for OxygenOS firmware (IN2013/IN2023)
        if ! grep -q "persist.vendor.radio.virtualcomm" build/portrom/images/odm/build.prop;then
            echo "persist.vendor.radio.virtualcomm=1" >> build/portrom/images/odm/build.prop
        fi
        rm -rf build/portrom/images/odm/bin/hw/vendor.oplus.hardware.charger@1.0-service \
            build/portrom/images/odm/bin/hw/vendor.oplus.hardware.wifi@1.1-service \
            build/portrom/images/odm/etc/init/vendor.oneplus.faceunlock.hal@1.0-service.rc \
            build/portrom/images/odm/etc/init/vendor.oplus.hardware.charger@1.0-service.rc \
            build/portrom/images/odm/etc/init/vendor.oplus.hardware.felica@1.0-service.rc \
            build/portrom/images/odm/etc/init/vendor.oplus.hardware.midas@1.0-service.rc \
            build/portrom/images/odm/etc/init/vendor.oplus.hardware.wifi@1.1-service-qcom.rc \
            build/portrom/images/odm/etc/vintf/manifest/manifest_opfaceunlock.xml \
            build/portrom/images/odm/etc/vintf/manifest/manifest_oplus_charger.xml \
            build/portrom/images/odm/etc/vintf/manifest/manifest_oplus_cryptoeng_hidl.xml \
            build/portrom/images/odm/etc/vintf/manifest/manifest_oplus_felica.xml \
            build/portrom/images/odm/etc/vintf/manifest/manifest_oplus_midas.xml \
            build/portrom/images/odm/etc/vintf/manifest/oplus_wifi_service_device.xml \
            build/portrom/images/odm/framework/vendor.oplus.hardware.wifi-V1.1-java.jar \
            build/portrom/images/odm/lib/vendor.oneplus.faceunlock.hal@1.0.so \
            build/portrom/images/odm/lib/vendor.oneplus.faceunlock.hal-V1-ndk_platform.so \
            build/portrom/images/odm/lib64/vendor.oneplus.faceunlock.hal@1.0.so \
            build/portrom/images/odm/lib64/vendor.oneplus.faceunlock.hal-V1-ndk_platform.so \
            build/portrom/images/odm/lib64/vendor.oplus.hardware.felica@1.0-impl.so \
            build/portrom/images/odm/lib64/vendor.oplus.hardware.felica@1.0.so \
            build/portrom/images/odm/lib64/vendor.oplus.hardware.subsys_radio-V1-ndk_platform.so \
            build/portrom/images/odm/lib64/vendor.oplus.hardware.subsys-V1-ndk_platform.so \
            build/portrom/images/odm/lib64/vendor.oplus.hardware.wifi@1.1.so
        # Nfc Fix
        # Only drop the old service once its replacement is in place.
        if [[ -f devices/common/nfc_fix_for_a13.zip ]] && unzip -o devices/common/nfc_fix_for_a13.zip -d ${work_dir}/build/portrom/images/;then
            rm -rf build/portrom/images/odm/bin/hw/vendor.oplus.hardware.nfc@1.0-service \
                build/portrom/images/odm/etc/init/vendor.oplus.hardware.nfc@1.0-service.rc \
                build/portrom/images/odm/etc/vintf/manifest/manifest_oplus_nfc.xml \
                build/portrom/images/odm/lib/vendor.oplus.hardware.nfc@1.0.so
        else
            yellow "nfc_fix_for_a13.zip not found, keeping the base's NFC service"
        fi
        if [[ -f devices/common/cryptoeng_fix_a13.zip ]];then
        # Fix Privacy related features(App lock, App hide)
            unzip -o devices/common/cryptoeng_fix_a13.zip -d ${work_dir}/build/portrom/images/
        fi
    fi
fi

if [[ ! -f build/portrom/images/vendor/lib64/vendor.oplus.hardware.radio-V2-ndk_platform.so ]] && [[ ${base_device_family} == "OPSM8350" ]];then
    blue "Fixing RIL..."
    unzip -o devices/common/ril_fix_A16_SM8350.zip -d ${work_dir}/build/portrom/images/vendor/
    rm -rf build/portrom/images/vendor/*/vendor.oplus.hardware.radio-V1-ndk_platform.so
fi

if [[ ${port_oplusrom_confidential_version} == "V16.1.0" ]];then
    blue "Fixing mediaserver crashes"
    unzip -o devices/common/16.1-sugar-talking.zip -d build/portrom/images/ 
fi

echo "ro.surface_flinger.game_default_frame_rate_override=120" >>  build/portrom/images/vendor/default.prop
# Unlock AI Call
#targetAICallAssistant=$(find build/portrom/images/ -name "HeyTapSpeechAssist.apk")
if [[ -f build/${app_patch_folder}/patched/HeyTapSpeechAssist.apk ]]; then
    blue "Copying already processed HeyTapSpeechAssist.apk"
    cp -rfv build/${app_patch_folder}/patched/HeyTapSpeechAssist.apk $targetAICallAssistant
elif [[ -f $targetAICallAssistant ]];then
        blue "Unlock AI Call"
        cp -rf $targetAICallAssistant tmp/$(basename $targetAICallAssistant).bak
        java -jar bin/apktool/APKEditor.jar d -f -i $targetAICallAssistant -o tmp/HeyTapSpeechAssist $extra_args
        targetSmali=$(find tmp -type f -name "AiCallCommonBean.smali")
        python3 bin/patchmethod_v2.py $targetSmali getSupportAiCall -return true 
        find tmp/HeyTapSpeechAssist -type f -name "*.smali" -exec sed -i "s/sget-object \([vp][0-9]\+\), Landroid\/os\/Build;->MODEL:Ljava\/lang\/String;/const-string \1, \"PLG110\"/g" {} +
        java -jar bin/apktool/APKEditor.jar b -f -i tmp/HeyTapSpeechAssist -o build/${app_patch_folder}/patched/HeyTapSpeechAssist.apk $extra_args
        cp -rfv build/${app_patch_folder}/patched/HeyTapSpeechAssist.apk $targetAICallAssistant 
fi
# patch_smali_with_apktool "HeyTapSpeechAssist.apk" "com/heytap/speechassist/aicall/setting/config/AiCallCommonBean.smali" ".method public final getSupportAiCall()Z/,/.end method" ".method public final getSupportAiCall()Z\n\t.locals 1\n\tconst\/4 v0, 0x1\n\treturn v0\n.end method" "regex"

ota_patched=false
if [[ $regionmark == "CN" ]];then
    cp -rf devices/common/OTA_CN.apk build/portrom/images/system_ext/app/OTA/OTA.apk && ota_patched=true

else
    cp -rf devices/common/OTA_IN.apk build/portrom/images/system_ext/app/OTA/OTA.apk && ota_patched=true
fi


if [[ $ota_patched == "false" ]];then
    # Remove OTA dm-verity
    targetOTA=$(find build/portrom/images/ -name "OTA.apk")
    if [[ -f build/${app_patch_folder}/patched/OTA.apk ]]; then
        blue "Reusing the already patched OTA.apk"
        cp -rfv build/${app_patch_folder}/patched/OTA.apk $targetOTA
    
    elif [[ -f $targetOTA ]];then
        blue "Removing OTA dm-verity"
        cp -rf $targetOTA tmp/$(basename $targetOTA).bak
        java -jar bin/apktool/APKEditor.jar d -f -i $targetOTA -o tmp/OTA $extra_args
        targetSmali=$(find tmp -type f -path "*/com/oplus/common/a.smali")
        python3 bin/patchmethod_v2.py -d tmp/OTA -k ro.boot.vbmeta.device_state locked -return false 
        java -jar bin/apktool/APKEditor.jar b -f -i tmp/OTA -o  build/${app_patch_folder}/patched/OTA.apk  $extra_args
         cp -rfv build/${app_patch_folder}/patched/OTA.apk $targetOTA
    fi
fi


    EXTENDED_MODELS=("PJF110" "PEEM00" "PEDM00" "LE2120" "LE2121" "LE2123" "KB2000" "KB2001" "KB2005" "KB2003" "LE2110" "LE2111" "LE2112" "LE2113" "IN2010" "IN2011" "IN2012" "IN2013" "IN2020" "IN2021" "IN2022" "IN2023")

    targetAIUnit=$(find build/portrom/images/ -name "AIUnit.apk")
    MODEL=PLG110
    # PKZ110 Reno 14 Pro
    # CPH2723 OnePlus 13s
    # CPH2671 Oppo Find N5 Global
    #CPH2749 OnePlus 15
    [[ $regionmark != CN ]] && MODEL=CPH2745

    if [[ -f build/${app_patch_folder}/patched/AIUnit.apk ]]; then
            blue "Copying already processed AIUnit.apk"
            cp -rfv build/${app_patch_folder}/patched/AIUnit.apk $targetAIUnit
        
    elif [[ -f $targetAIUnit ]];then
        blue "Unlock High-End AI features, Device Model: $MODEL"
        cp -rf $targetAIUnit tmp/$(basename $targetAIUnit).bak
        java -jar bin/apktool/APKEditor.jar d -f -i $targetAIUnit -o tmp/AIUnit $extra_args
        find tmp/AIUnit -type f -name "*.smali" -exec sed -i "s/sget-object \([vp][0-9]\+\), Landroid\/os\/Build;->MODEL:Ljava\/lang\/String;/const-string \1, \"$MODEL\"/g" {} +
        targetSmali=$(find tmp -type f -name "UnitConfig.smali")
        python3 bin/patchmethod_v2.py $targetSmali isAllWhiteConditionMatch
        python3 bin/patchmethod_v2.py $targetSmali isWhiteConditionsMatch
        python3 bin/patchmethod_v2.py $targetSmali isSupport

        unit_config_list=$(find tmp/AIUnit -type f -name "unit_config_list.json")
        jq --arg models_str "${EXTENDED_MODELS[*]}" '
    # Define the array variable
    ($models_str | split(" ")) as $new_models
    |

    # Map over the input JSON array
    map(
        if has("whiteModels") and (.whiteModels | type) == "string" then
        .whiteModels as $current |
        if $current == "" then
            .whiteModels = ($new_models | join(","))
        else
            ($current | split(",")) as $existing_models |
            ($new_models | map(select(. as $m | $existing_models | index($m) == null))) as $unique_models |
            if ($unique_models | length) > 0 then
            .whiteModels = $current + "," + ($unique_models | join(","))
            else . end
        end
        else . end
        |

        if has("minAndroidApi") then .minAndroidApi = 30 else . end
    )
    ' $unit_config_list > ${unit_config_list}.bak && mv ${unit_config_list}.bak ${unit_config_list}
        java -jar bin/apktool/APKEditor.jar b -f -i tmp/AIUnit -o build/${app_patch_folder}/patched/AIUnit.apk  $extra_args
        cp -rfv build/${app_patch_folder}/patched/AIUnit.apk $targetAIUnit 
    fi

if [[ $port_android_version == 16 || $port_android_version == 17 ]] && [[ $base_android_version -lt 15 ]] ;then
    # workaround fix AI Eraser
    cp build/portrom/images/odm/lib64/libaiboost.so build/portrom/images/my_product/lib64/libaiboost.so
    # sed -i 's|^/odm/lib64/libaiboost\.so.*$|/odm/lib64/libaiboost\.so u:object_r:same_process_hal_file:s0|' build/portrom/images/config/odm_file_contexts
    # echo "/(vendor|odm)/lib(64)?/libaiboost\.so  u:object_r:same_process_hal_file:s0" >> build/portrom/images/vendor/etc/selinux/vendor_file_contexts
fi

if [[ -f devices/common/xeutoolbox.zip ]] && [[ $base_android_version -lt 15 ]] && [[ ${portIsColorOSGlobal} != true ]];then
    blue "Integrated Xiami EU xeutoolbox"
    # this causes OOS/Cos 16.0.1 boot into bootloader
    #python3 bin/insert_selinux_policy.py build/portrom/images/system_ext/etc/selinux/system_ext_sepolicy.cil --config ${work_dir}/devices/common/xeu_toolbox_policy.json
    #echo "/system_ext/xbin/xeu_toolbox  u:object_r:xeu_toolbox_exec:s0" >> build/portrom/images/system_ext/etc/selinux/system_ext_file_contexts
    
    echo "/system_ext/xbin/xeu_toolbox  u:object_r:toolbox_exec:s0" >> build/portrom/images/config/system_ext_file_contexts
    echo "/system_ext/xbin/xeu_toolbox  u:object_r:toolbox_exec:s0" >> build/portrom/images/system_ext/etc/selinux/system_ext_file_contexts
    echo "(allow init toolbox_exec (file ((execute_no_trans))))" >> build/portrom/images/system_ext/etc/selinux/system_ext_sepolicy.cil
    unzip -o devices/common/xeutoolbox.zip -d build/portrom/images/
elif [[ $base_android_version -lt 15 ]];then
    targetGallery=$(find build/portrom/images/ -name "OppoGallery2.apk")
    if [[ -f build/${app_patch_folder}/patched/OppoGallery2.apk ]]; then
            blue "Copying already processed OppoGallery2"
            cp -rfv build/${app_patch_folder}/patched/OppoGallery2.apk $targetGallery
        
    elif [[ -f $targetGallery ]];then
        blue "Unlock AI Editor"
        cp -rf $targetGallery tmp/$(basename $targetGallery).bak
        java -jar bin/apktool/APKEditor.jar d -f -i $targetGallery -o tmp/Gallery $extra_args
        python3 bin/patchmethod_v2.py -d tmp/Gallery -k "const-string.*\"ro.product.first_api_level\"" -hook "     const/16 reg, 0x22" 
        java -jar bin/apktool/APKEditor.jar b -f -i tmp/Gallery -o build/${app_patch_folder}/patched/OppoGallery2.apk $extra_args
        # COS17: Photo Agent (AI retouch) is behind a device whitelist, so the
        # editor never shows it on ported devices. See bin/patch_gallery_photo_agent.py.
        if [[ "${port_oplusrom_version%%.*}" == "17" ]];then
            python3 bin/patch_gallery_photo_agent.py build/${app_patch_folder}/patched/OppoGallery2.apk tmp/OppoGallery2.agent.apk
            case $? in
                0) otatools/bin/zipalign -f -p 4 tmp/OppoGallery2.agent.apk build/${app_patch_folder}/patched/OppoGallery2.apk \
                       || error "Failed to align the Photo Agent Gallery"
                   # The rewrite drops the stock signing block, and PackageManager skips an
                   # unsigned Gallery at boot (no Photos app). Put it back after zipalign.
                   python3 bin/apk_copy_sigblock.py tmp/OppoGallery2.apk.bak build/${app_patch_folder}/patched/OppoGallery2.apk \
                       || { error "Failed to restore the Gallery signing block"; exit 1; }
                   blue "Gallery: Photo Agent enabled" ;;
                2) ;;
                *) yellow "Gallery: Photo Agent check not found; the editor will not offer it" ;;
            esac
            rm -f tmp/OppoGallery2.agent.apk
        fi
        cp -rfv build/${app_patch_folder}/patched/OppoGallery2.apk $targetGallery
    fi
fi

if [[ ${base_device_family} == "OPSM8250" ]] || [[ ${base_device_family} == "OPSM8350" ]];then
    # Patch Battery Health Maximum capacity
    targetBattery=$(find build/portrom/images/ -name "Battery.apk")
    if [[ -f build/${app_patch_folder}/patched/Battery.apk ]]; then
        blue "Copying already processed Battery"
        cp -rfv build/${app_patch_folder}/patched/Battery.apk $targetBattery
     
    elif  [[ -f $targetBattery ]];then
        blue "Patch Battery Health Maximum capacity"
        cp -rf $targetBattery tmp/$(basename $targetBattery).bak
        java -jar bin/apktool/APKEditor.jar d -f -i $targetBattery -o tmp/Battery $extra_args
        # Steady health value; the raw one jumps. See bin/patch_battery_health.py.
        python3 bin/patch_battery_health.py tmp/Battery \
            || python3 bin/patchmethod_v2.py -d tmp/Battery/ -k "getUIsohValue" -m devices/common/patch_battery_soh.txt
        # Charging limit: these kernels have no chg_up_limit node, so the limit is
        # shown but never applied. See bin/patch_battery_charge_limit.py.
        python3 bin/patch_battery_charge_limit.py tmp/Battery \
            || yellow "Battery: charging limit hook not found; the limit will not work"
        java -jar bin/apktool/APKEditor.jar b -f -i tmp/Battery -o build/${app_patch_folder}/patched/Battery.apk $extra_args
        cp -rfv build/${app_patch_folder}/patched/Battery.apk $targetBattery 
    fi
fi 


targetSettings=$(find build/portrom/images/ -name "Settings.apk")

if [[ $port_android_version -ge 16 ]];then
    if [[ -f $targetSettings ]];then
        blue "Adding credits to ROM version (shoutout to tg/tenseimods!)"
        cp -rf $targetSettings tmp/$(basename $targetSettings).bak
        java -jar bin/apktool/APKEditor.jar d -f -i $targetSettings -o tmp/Settings $extra_args
        targetSmali=$(find tmp -type f -name "AboutDeviceOtaUpdatePreference.smali")
        python3 bin/patchmethod.py $targetSmali updateOsVersion "    .registers 3
        const-string v0, \"${port_oplusrom_version}\"
        iget-object p0, p0, Lcom/oplus/settings/widget/preference/AboutDeviceOtaUpdatePreference;->mModelBuildNumber:Landroid/widget/TextView;
        if-eqz p0, :cond_b
        invoke-virtual {p0, v0}, Landroid/widget/TextView;->setText(Ljava/lang/CharSequence;)V
        :cond_b
        return-void"
        java -jar bin/apktool/APKEditor.jar b -f -i tmp/Settings -o $targetSettings $extra_args
    fi
fi

if [[ ${regionmark} != "CN" ]] && [[ ${base_product_model} != "IN20*" ]];then
    if [[ -f $targetSettings ]];then
        blue "Charging info in Settings"
        cp -rf $targetSettings tmp/$(basename $targetSettings).bak
        java -jar bin/apktool/APKEditor.jar d -f -i $targetSettings -o tmp/Settings $extra_args
        targetSmali=$(find tmp -type f -name "DeviceChargeInfoController.smali")
        python3 bin/patchmethod_v2.py $targetSmali isPreferenceSupport
        java -jar bin/apktool/APKEditor.jar b -f -i tmp/Settings -o $targetSettings $extra_args
    fi
fi 

# -- Eye Comfort APK replacement --------------------------------------------------
# Replace com.oplus.eyeprotect with patched version
targetEyeProtect=$(find build/portrom/images/ -name "EyeProtect.apk" -o -name "OplusEyeProtect.apk" | head -n1)
if [[ -z "$targetEyeProtect" ]]; then
    targetEyeProtect=$(find build/portrom/images/ -path "*/com.oplus.eyeprotect/*" -name "*.apk" | head -n1)
fi
# EyeProtect needs WRITE_SECURE_SETTINGS, which only the platform key grants.
# The patched APK is signed with a different OPlus key than e.g. the COS17
# PYB110 platform, and then crashes on start ("Permission denial, must have
# one of: [android.permission.WRITE_SECURE_SETTINGS]"). Only swap it in when
# its signer matches the portrom's framework-res.apk.
apk_signer_digest() {
    otatools/bin/apksigner verify --min-sdk-version 30 --print-certs "$1" 2>/dev/null \
        | grep -m1 "certificate SHA-256 digest" | awk '{print $NF}'
}
eyeprotect_key_ok=false
if [[ -n "$targetEyeProtect" ]] && [[ -f devices/common/eyecomfortpatch.apk ]]; then
    platform_apk=$(find build/portrom/images/system -name "framework-res.apk" | head -n1)
    platform_digest=$(apk_signer_digest "$platform_apk")
    patch_digest=$(apk_signer_digest devices/common/eyecomfortpatch.apk)
    [[ -n "$platform_digest" && "$platform_digest" == "$patch_digest" ]] && eyeprotect_key_ok=true
fi
if [[ -n "$targetEyeProtect" ]] && [[ -f devices/common/eyecomfortpatch.apk ]] && [[ "$eyeprotect_key_ok" != "true" ]]; then
    yellow "eyecomfortpatch.apk is not signed with this ROM's platform key -- keeping stock Eye Comfort"
elif [[ -n "$targetEyeProtect" ]] && [[ -f devices/common/eyecomfortpatch.apk ]]; then
    blue "Replacing Eye Comfort APK with patched version"
    cp -rfv devices/common/eyecomfortpatch.apk "$targetEyeProtect"
    green "Eye Comfort APK replaced"
elif [[ -z "$targetEyeProtect" ]]; then
    yellow "Eye Comfort APK not found in portrom -- skipping replacement"
else
    yellow "devices/common/eyecomfortpatch.apk not found -- skipping Eye Comfort replacement"
fi

# -- Wallpapers & Styles APK replacement ------------------------------------------
targetWallpapers=$(find build/portrom/images/ -name "Wallpaper.apk" -o -name "OplusWallpaper.apk" -o -name "OplusWallpapers.apk" | head -n1)
if [[ -z "$targetWallpapers" ]]; then
    targetWallpapers=$(find build/portrom/images/ -path "*/com.oplus.wallpapers/*" -name "*.apk" | head -n1)
fi
if [[ -n "$targetWallpapers" ]] && [[ -f devices/common/wallpapersfix.apk ]]; then
    blue "Replacing Wallpapers & Styles APK with patched version"
    cp -rfv devices/common/wallpapersfix.apk "$targetWallpapers"
    green "Wallpapers & Styles APK replaced"
elif [[ -z "$targetWallpapers" ]]; then
    yellow "Wallpapers & Styles APK not found in portrom -- skipping replacement"
else
    yellow "devices/common/wallpapersfix.apk not found -- skipping Wallpapers & Styles replacement"
fi

# -- SystemUI APK replacement -----------------------------------------------------
targetSystemUI=$(find build/portrom/images/ -name "SystemUI.apk" | head -n1)
if [[ -z "$targetSystemUI" ]]; then
    targetSystemUI=$(find build/portrom/images/ -path "*/com.android.systemui/*" -name "*.apk" | head -n1)
fi
if [[ -n "$targetSystemUI" ]] && [[ -f devices/common/SystemUI.apk ]]; then
    blue "Replacing SystemUI APK with patched version"
    cp -rfv devices/common/SystemUI.apk "$targetSystemUI"
    green "SystemUI APK replaced"
elif [[ -z "$targetSystemUI" ]]; then
    yellow "SystemUI APK not found in portrom -- skipping replacement"
else
    yellow "devices/common/SystemUI.apk not found -- skipping SystemUI replacement"
fi

# -- Settings APK replacement (ColorOS Global only) -------------------------------
if [[ "$portIsColorOSGlobal" == true ]]; then
    if [[ -f devices/common/settingspatch.apk ]]; then
        if [[ -n "$targetSettings" ]] && [[ -f "$targetSettings" ]]; then
            blue "ColorOS Global detected -- replacing Settings APK with patched version"
            cp -rfv devices/common/settingspatch.apk "$targetSettings"
            green "Settings APK replaced for ColorOS Global"
        else
            yellow "Settings.apk not found in portrom -- skipping Settings replacement"
        fi
    else
        yellow "devices/common/settingspatch.apk not found -- skipping Settings replacement"
    fi

    # -- Software Update APK replacement (ColorOS Global only) ----------------------
    targetSoftwareUpdate=$(find build/portrom/images/ -name "SoftwareUpdate.apk" -o -name "OplusOTA.apk" -o -name "OTA.apk" | head -n1)
    if [[ -z "$targetSoftwareUpdate" ]]; then
        targetSoftwareUpdate=$(find build/portrom/images/ -path "*/com.oplus.ota/*" -name "*.apk" | head -n1)
    fi
    if [[ -f devices/common/softwareupdate.apk ]]; then
        if [[ -n "$targetSoftwareUpdate" ]] && [[ -f "$targetSoftwareUpdate" ]]; then
            blue "ColorOS Global detected -- replacing Software Update APK with patched version"
            cp -rfv devices/common/softwareupdate.apk "$targetSoftwareUpdate"
            green "Software Update APK replaced for ColorOS Global"
        else
            yellow "Software Update APK not found in portrom -- skipping Software Update replacement"
        fi
    else
        yellow "devices/common/softwareupdate.apk not found -- skipping Software Update replacement"
    fi
fi

targetOplusLauncher=$(find build/portrom/images/ -name "OplusLauncher.apk")
if [[ -z "$targetOplusLauncher" ]]; then
    targetOplusLauncher=$(find build/portrom/images/ -path "*/com.oplus.launcher/*" -name "*.apk" | head -n1)
fi

# -- System Launcher APK replacement ----------------------------------------------
if [[ -n "$targetOplusLauncher" ]] && [[ -f devices/common/systemlauncherpatch.apk ]]; then
    blue "Replacing System Launcher APK with patched version"
    cp -rfv devices/common/systemlauncherpatch.apk "$targetOplusLauncher"
    green "System Launcher APK replaced"
elif [[ -z "$targetOplusLauncher" ]]; then
    yellow "System Launcher APK not found in portrom -- skipping System Launcher replacement"
else
    yellow "devices/common/systemlauncherpatch.apk not found -- skipping System Launcher replacement"
fi

if [[ -f $targetOplusLauncher ]] && [[ $base_product_first_api_level -gt 34 ]];then
     blue "Unlock RAM display"
     cp -rf $targetOplusLauncher tmp/$(basename $targetOplusLauncher).bak
     java -jar bin/apktool/APKEditor.jar d -f -i $targetOplusLauncher -o tmp/OplusLauncher $extra_args
     targetSmali=$(find tmp -type f -path "*/com/oplus/basecommon/util/SystemPropertiesHelper.smali")
     python3 bin/patchmethod_v2.py $targetSmali getFirstApiLevel ".locals 1\n\tconst/16 v0, 0x22\n\treturn v0"
     java -jar bin/apktool/APKEditor.jar b -f -i tmp/OplusLauncher -o $targetOplusLauncher $extra_args
fi

# Circle to Search from the gesture bar (COS17 CN, when the COS17 CN block
# below adds the Google app): the CN launcher keeps Circle to Search off
# (!CN_VERSION), sends the long press to Breeno, and on a phone without a
# taskbar only offers it with the gesture bar hidden. Its startAssistant route
# also does nothing on CN. bin/patch_cn_circle_to_search.py opens the gates and
# starts it through ContextualSearchManager, which needs
# ACCESS_CONTEXTUAL_SEARCH (signature|privileged, allowlisted here).
if [[ -f $targetOplusLauncher ]] && [[ "${port_oplusrom_version%%.*}" == "17" ]] && [[ $regionmark == "CN" ]] && \
   [[ -f devices/common/gms_cos17cn/GoogleVelvet_CTS/GoogleVelvet_CTS.apk ]];then
    blue "COS17 CN: Circle to Search from the gesture bar (OplusLauncher)"
    rm -rf tmp/OplusLauncherCts
    cp -f $targetOplusLauncher tmp/OplusLauncher.cts.stock.apk
    java -jar bin/apktool/APKEditor.jar d -f -i tmp/OplusLauncher.cts.stock.apk -o tmp/OplusLauncherCts $extra_args
    if python3 bin/patch_cn_circle_to_search.py tmp/OplusLauncherCts;then
        java -jar bin/apktool/APKEditor.jar b -f -i tmp/OplusLauncherCts -o tmp/OplusLauncher.cts.apkeditor.apk $extra_args
        # Stock resources (see SystemUI below), patched dex and manifest.
        python3 bin/apk_swap_dex.py tmp/OplusLauncher.cts.stock.apk tmp/OplusLauncher.cts.apkeditor.apk tmp/OplusLauncher.cts.dex.apk && \
        python3 bin/apk_swap_manifest.py tmp/OplusLauncher.cts.dex.apk tmp/OplusLauncher.cts.apkeditor.apk tmp/OplusLauncher.cts.unaligned.apk && \
        otatools/bin/zipalign -f -p 4 tmp/OplusLauncher.cts.unaligned.apk $targetOplusLauncher && \
        python3 bin/apk_copy_sigblock.py tmp/OplusLauncher.cts.stock.apk $targetOplusLauncher || error "Circle to Search: OplusLauncher rebuild failed"
        rm -rf "$(dirname $targetOplusLauncher)/oat"
        cat > build/portrom/images/system_ext/etc/permissions/privapp-permissions-brina-cts.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<permissions>
    <privapp-permissions package="com.android.launcher">
        <permission name="android.permission.ACCESS_CONTEXTUAL_SEARCH" />
    </privapp-permissions>
</permissions>
EOF
        green "Circle to Search: OplusLauncher patched"
    else
        yellow "Circle to Search: OplusLauncher gates not found, long press on the gesture bar stays off"
        cp -f tmp/OplusLauncher.cts.stock.apk $targetOplusLauncher
    fi
    rm -rf tmp/OplusLauncherCts tmp/OplusLauncher.cts.*.apk
fi

targetSystemUI=$(find build/portrom/images/ -name "SystemUI.apk")
if [[ -f build/${app_patch_folder}/patched/SystemUI.apk ]]; then
        blue "Copying already processed SystemUI.apk"
        cp -rfv build/${app_patch_folder}/patched/SystemUI.apk $targetSystemUI
     
elif [[ -f "$targetSystemUI" ]]; then
    
    cp -rf $targetSystemUI tmp/$(basename $targetSystemUI).bak
    java -jar bin/apktool/APKEditor.jar d -f -i $targetSystemUI -o tmp/SystemUI $extra_args
    blue "Unlock panoramic full screen AOD"
    targetSmoothTransitionControllerSmali=$(find tmp/SystemUI -type f -name "SmoothTransitionController.smali")
    python3 bin/patchmethod_v2.py "$targetSmoothTransitionControllerSmali" setPanoramicStatusForApplication
    python3 bin/patchmethod_v2.py "$targetSmoothTransitionControllerSmali" setPanoramicSupportAllDayForApplication

    targetAODDisplayUtilSmali=$(find tmp/SystemUI -type f -name "AODDisplayUtil.smali")
    python3 bin/patchmethod_v2.py "$targetAODDisplayUtilSmali" isPanoramicProcessTypeNotSupportAllDay -return false
    if [[ $base_product_first_api_level -gt 34 ]];then
    targetStatusBarFeatureOptionSmali=$(find tmp/SystemUI -type f -name "StatusBarFeatureOption.smali")
    python3 bin/patchmethod_v2.py "$targetStatusBarFeatureOptionSmali" isChargeVoocSpecialColorShow -return true
    targetAodFeatureOptionSmali=$(find tmp/SystemUI -type f -name "AodFeatureOption.smali")
    fi
    python3 bin/patchmethod_v2.py $targetAodFeatureOptionSmali isSupportRamLessAod -return true
    python3 bin/patchmethod_v2.py $targetAodFeatureOptionSmali isSupportLTPO1HzAOD -return true
    python3 bin/patchmethod_v2.py $targetAodFeatureOptionSmali isDisableAodAlwaysOnDisplayMode -return false
    python3 bin/patchmethod_v2.py $targetAodFeatureOptionSmali SmoothTransitionController -return true
    if [[ $regionmark != "CN" ]];then
        blue "Unlock MyDevice"
        targetSmali=$(find tmp -type f -name "FeatureOption.smali")
        python3 bin/patchmethod_v2.py $targetSmali isSupportMyDevice
    fi
    if [[ $portIsFindX9Ultra == true ]];then
        # The status bar / shade clock only listens for oneplus_red_one_enable
        # on the OnePlus flavor. Open just that listener, not the flavor.
        blue "Enabling the OnePlus red 1 in the SystemUI clock"
        python3 bin/patch_red_one.py systemui tmp/SystemUI || yellow "SystemUI red 1 gate not found; the status bar clock stays white"
    fi
    # COS17 CN with the Google apps (COS17 CN block below): AssistManager drops
    # every startAssist on CN (isExpRegion), so the power key cannot reach
    # Gemini. See bin/patch_cn_systemui_assist.py.
    if [[ "${port_oplusrom_version%%.*}" == "17" ]] && [[ $regionmark == "CN" ]] && \
       [[ -f devices/common/gms_cos17cn/core/app/GoogleGemini/GoogleGemini.apk ]];then
        blue "COS17 CN: let SystemUI start the default assistant (power key -> Gemini)"
        python3 bin/patch_cn_systemui_assist.py tmp/SystemUI || error "SystemUI assist gate not found"
    fi
    # tmp workaround
    for style_xml_file in $(find tmp/SystemUI -name "styles.xml");do
        sed -i "s/style\/null/7f1403f6/g" $style_xml_file
    done
    java -jar bin/apktool/APKEditor.jar b -f -i tmp/SystemUI -o tmp/SystemUI.apkeditor.apk $extra_args
    # APKEditor's resource rebuild mangles A17 framework colors (@android:color/system_*_dark
    # -> invalid ?attr), crash-looping SystemUI (black screen flashes). Keep stock resources,
    # take only the patched dex.
    python3 bin/apk_swap_dex.py tmp/$(basename $targetSystemUI).bak tmp/SystemUI.apkeditor.apk tmp/SystemUI.unaligned.apk
    otatools/bin/zipalign -f -p 4 tmp/SystemUI.unaligned.apk build/${app_patch_folder}/patched/SystemUI.apk
    # the dex swap drops the stock v3 signing block -> unsigned APK, which PM
    # refuses to install (no SystemUI at all). Put the stock block back.
    python3 bin/apk_copy_sigblock.py tmp/$(basename $targetSystemUI).bak build/${app_patch_folder}/patched/SystemUI.apk || error "Failed to restore SystemUI signing block"
    rm -f tmp/SystemUI.apkeditor.apk tmp/SystemUI.unaligned.apk
    cp -rfv build/${app_patch_folder}/patched/SystemUI.apk $targetSystemUI
fi
# The port's prebuilt SystemUI oat/vdex was compiled from the stock dex, so ART
# rejects it for the patched dex and SystemUI runs interpreted (laggy) until
# background dexopt. Drop it so it is compiled fresh for the patched APK.
if [[ -f "$targetSystemUI" ]] && [[ -f build/${app_patch_folder}/patched/SystemUI.apk ]] && [[ -d "$(dirname $targetSystemUI)/oat" ]];then
    rm -rf "$(dirname $targetSystemUI)/oat"
    blue "Removed stale SystemUI oat"
fi

targetAOD=$(find build/portrom/images/ -name "Aod.apk")

if [[ -f $targetAOD ]] && [[ $base_product_first_api_level -le 35 ]] ;then
    blue "Force enable all-day AOD for older devices"
    cp -rf $targetAOD tmp/$(basename $targetAOD).bak
    java -jar bin/apktool/APKEditor.jar d -f -i $targetAOD -o tmp/Aod $extra_args
    targetCommonUtilsSmali=$(find tmp -type f -path "*/com/oplus/aod/util/CommonUtils.smali")
    targetSettingsSmali=$(find tmp -type f -path "*/com/oplus/aod/util/SettingsUtils.smali")
    python3 bin/patchmethod_v2.py $targetCommonUtilsSmali isSupportFullAod -return true
    python3 bin/patchmethod_v2.py $targetCommonUtilsSmali isFirstApiLevelOS16 -return true
    # ColorOS 16.1 gates the inspiration-continuity AOD picker on a per-user
    # secure setting that older bases never seed. Only force the capability
    # read when this marker is present.
    if [[ ${port_android_version:-0} -ge 16 ]] && \
       grep -qF 'oplus_keyguard_workshop_aod_support' "${targetCommonUtilsSmali}"; then
        python3 bin/patch_inspiration_aod_gate.py "${targetCommonUtilsSmali}" || exit 1
    fi
    python3 bin/patchmethod_v2.py $targetSettingsSmali getKeyAodAllDaySupportSettings -return true
    java -jar bin/apktool/APKEditor.jar b -f -i tmp/Aod -o $targetAOD $extra_args
fi

# Wallpapers contains a second copy of the ColorOS 16.1 workshop-AOD gate.
# Patch it only when the marker is present so older builds remain untouched.
# On a Find X9 Ultra port it also gets the OnePlus red 1 entry unhidden.
targetWallpapers=$(find build/portrom/images/ -type f -name "Wallpapers.apk" -print -quit)
wallpapersAodGate=false
wallpapersRedOne=false
if [[ -f "${targetWallpapers}" ]] && [[ ${port_android_version:-0} -ge 16 ]] && \
   grep -aFq 'oplus_keyguard_workshop_aod_support' "${targetWallpapers}"; then
    wallpapersAodGate=true
fi
if [[ -f "${targetWallpapers}" ]] && [[ $portIsFindX9Ultra == true ]] && \
   unzip -p "${targetWallpapers}" 'classes*.dex' 2>/dev/null | grep -aqF 'oplus_red_one'; then
    wallpapersRedOne=true
fi
if [[ $wallpapersAodGate == true || $wallpapersRedOne == true ]]; then
    cp -p -- "${targetWallpapers}" "tmp/$(basename "${targetWallpapers}").bak" || exit 1
    java -jar bin/apktool/APKEditor.jar d -f -i "${targetWallpapers}" -o tmp/Wallpapers $extra_args || exit 1
    wallpapersPatched=false
    if [[ $wallpapersAodGate == true ]]; then
        # The gate moves between builds (16.1: rely/utils/m$z.smali, COS17:
        # rely/utils/AppFeatureUtil$isSupportInspirationAod$2.smali), so find it
        # by its marker. Unpatched, Wallpapers & style hides the Flux (Seamless)
        # themes even though AOD itself offers Seamless.
        mapfile -t targetWallpapersGateSmali < <(grep -rlF 'oplus_keyguard_workshop_aod_support' tmp/Wallpapers --include='*.smali')
        if (( ${#targetWallpapersGateSmali[@]} > 0 )); then
            for gateSmali in "${targetWallpapersGateSmali[@]}"; do
                python3 bin/patch_inspiration_aod_gate.py "${gateSmali}" || exit 1
            done
            wallpapersPatched=true
        else
            yellow "Wallpapers.apk has no recognizable inspiration-AOD gate; keeping its original logic"
        fi
    fi
    if [[ $wallpapersRedOne == true ]]; then
        # Wallpapers & style > "OnePlus red 1" is the switch for
        # Settings.System oneplus_red_one_enable; it is listed only on OnePlus.
        blue "Showing the OnePlus red 1 switch in Wallpapers & style"
        if python3 bin/patch_red_one.py wallpapers tmp/Wallpapers; then
            wallpapersPatched=true
        else
            yellow "Wallpapers red 1 gate not found; the red 1 switch stays hidden"
        fi
    fi
    if [[ $wallpapersPatched == true ]]; then
        java -jar bin/apktool/APKEditor.jar b -f -i tmp/Wallpapers -o "${targetWallpapers}" $extra_args || exit 1
    fi
fi

# OnePlus red 1 on the lockscreen clocks (KeyguardPersonalityClocks) and the
# AOD clock (VariUIEngine), Find X9 Ultra ports only. Both apps already ship
# the red 1 and read oneplus_red_one_enable, but only when the brand is
# OnePlus. Same dex swap + stock signing block as OSee: ColorOS refuses
# re-signed oplus apps.
if [[ $portIsFindX9Ultra == true ]]; then
    for redOneEntry in "KeyguardPersonalityClocks:clocks" "VariUIEngine:aod"; do
        redOneApp=${redOneEntry%%:*}
        redOneMode=${redOneEntry##*:}
        redOneApk=$(find build/portrom/images -type f -path "*/${redOneApp}/${redOneApp}.apk" -print -quit 2>/dev/null)
        if [[ ! -f "${redOneApk}" ]] || \
           ! unzip -p "${redOneApk}" 'classes*.dex' 2>/dev/null | grep -aqF 'oneplus_red_one_enable'; then
            yellow "${redOneApp}.apk has no red 1 support; skipping"
            continue
        fi
        blue "Enabling the OnePlus red 1 in ${redOneApp}"
        rm -rf "tmp/${redOneApp}" tmp/${redOneApp}.*.apk
        cp -p -- "${redOneApk}" "tmp/${redOneApp}.stock.apk" || exit 1
        java -jar bin/apktool/APKEditor.jar d -f -i "tmp/${redOneApp}.stock.apk" -o "tmp/${redOneApp}" $extra_args || exit 1
        if python3 bin/patch_red_one.py "${redOneMode}" "tmp/${redOneApp}"; then
            java -jar bin/apktool/APKEditor.jar b -f -i "tmp/${redOneApp}" -o "tmp/${redOneApp}.apkeditor.apk" $extra_args || exit 1
            python3 bin/apk_swap_dex.py "tmp/${redOneApp}.stock.apk" "tmp/${redOneApp}.apkeditor.apk" "tmp/${redOneApp}.unaligned.apk" || exit 1
            otatools/bin/zipalign -f -p 4 "tmp/${redOneApp}.unaligned.apk" "${redOneApk}" || exit 1
            python3 bin/apk_copy_sigblock.py "tmp/${redOneApp}.stock.apk" "${redOneApk}" || error "Failed to restore ${redOneApp} signing block"
            # prebuilt oat/vdex was compiled from the stock dex
            rm -rf "$(dirname "${redOneApk}")/oat"
        else
            yellow "${redOneApp} red 1 gate not found; keeping the stock APK"
        fi
        rm -rf "tmp/${redOneApp}" tmp/${redOneApp}.*.apk
    done
fi

# OnePlus 16 "Classic" live wallpapers (the 3 galaxy swirls) on Find X9 Ultra
# ports, next to the X9 Ultra's own Lighthouse ones. The OPPO WallpaperChooser
# already has the Pokemon{1,2,3}VideoWallpaper classes and turns each on when
# its video exists; only its manifest leaves them out. Add the services,
# taking just the rebuilt manifest into the stock APK (stock resources and dex,
# stock signing block), ship the videos and stills, list them in
# mix_wallpaper_config.json, and give the system picker thumbnails 3-5 through
# a small extra overlay so the port's own overlay stays untouched.
classicDir=devices/common/op16_classic_wallpapers
if [[ $portIsFindX9Ultra == true ]] && [[ -d ${classicDir} ]]; then
    classicChooser=$(find build/portrom/images -type f -path "*/WallpaperChooser/WallpaperChooser.apk" -print -quit 2>/dev/null)
    classicLive=build/portrom/images/my_product/decouping_wallpaper/default/liveWallpaper
    classicCommon=build/portrom/images/my_product/decouping_wallpaper/common
    if [[ -f "${classicChooser}" ]] && \
       unzip -p "${classicChooser}" 'classes*.dex' 2>/dev/null | grep -aqF 'service/video/op/Pokemon3VideoWallpaper'; then
        blue "Adding the OnePlus 16 Classic live wallpapers"
        rm -rf tmp/WallpaperChooser tmp/WallpaperChooser.*.apk
        cp -p -- "${classicChooser}" tmp/WallpaperChooser.stock.apk || exit 1
        java -jar bin/apktool/APKEditor.jar d -f -i tmp/WallpaperChooser.stock.apk -o tmp/WallpaperChooser $extra_args || exit 1
        if python3 bin/add_classic_live_wallpapers.py manifest tmp/WallpaperChooser; then
            java -jar bin/apktool/APKEditor.jar b -f -i tmp/WallpaperChooser -o tmp/WallpaperChooser.apkeditor.apk $extra_args || exit 1
            python3 bin/apk_swap_manifest.py tmp/WallpaperChooser.stock.apk tmp/WallpaperChooser.apkeditor.apk tmp/WallpaperChooser.unaligned.apk || exit 1
            otatools/bin/zipalign -f -p 4 tmp/WallpaperChooser.unaligned.apk "${classicChooser}" || exit 1
            python3 bin/apk_copy_sigblock.py tmp/WallpaperChooser.stock.apk "${classicChooser}" || error "Failed to restore WallpaperChooser signing block"
            rm -rf "$(dirname "${classicChooser}")/oat"
            mkdir -p "${classicLive}" "${classicCommon}" build/portrom/images/my_product/overlay
            cp -f "${classicDir}"/Pokemon_[123].mp4 "${classicLive}/" || exit 1
            cp -f "${classicDir}"/op16_classic_[123].webp "${classicCommon}/" || exit 1
            python3 bin/add_classic_live_wallpapers.py config "${classicLive}/mix_wallpaper_config.json" || exit 1
            python3 bin/add_classic_live_wallpapers.py info build/portrom/images/my_product/decouping_wallpaper/wallpaper_info.xml || exit 1
            cp -f "${classicDir}/BrinaClassicLiveWallpaperOverlay.apk" build/portrom/images/my_product/overlay/ || exit 1
            green "OnePlus 16 Classic live wallpapers added"
        else
            yellow "WallpaperChooser manifest not recognised; skipping the Classic live wallpapers"
        fi
        rm -rf tmp/WallpaperChooser tmp/WallpaperChooser.*.apk
    else
        yellow "WallpaperChooser has no Pokemon wallpaper services; skipping the Classic live wallpapers"
    fi
fi
sparkle "🗑️  debloat era"
yellow "Debloating... taking out the trash, and the trash is bloatware."
# List of apps to be removed

# Never debloated, whatever the lists below match: photos, contacts/dialer, SMS.
is_protected_app() {
    case "${1,,}" in
        *photo*|*gallery*|*contacts*|*mms*|*messag*|*telephony*) return 0 ;;
        # the only browser on a CN ROM
        browser) [[ $regionmark == "CN" ]] ;;
        *) return 1 ;;
    esac
}

# Removes every app whose folder name contains $1. Looks only at direct children
# of app/, priv-app/ and del-app/, so folders of other kinds cannot match.
debloat_remove() {
    local app_dir
    while IFS= read -r app_dir; do
        if is_protected_app "$(basename "$app_dir")"; then
            yellow "Keeping protected app: $app_dir"
            continue
        fi
        yellow "Removing directory: $app_dir"
        rm -rf "$app_dir"
    done < <(find build/portrom/images/ -type d -name "*$1*" \
        \( -path "*/app/*" -o -path "*/priv-app/*" -o -path "*/del-app/*" \) -prune | grep -E "/(app|priv-app|del-app)/[^/]+$")
}

debloat_apps=("HeartRateDetect" "Browser")
#kept_apps=("Clock" "FileManager" "KeKeThemeSpace" "SogouInput" "Weather" "Calendar")
#kept_apps=("BackupAndRestore" "Calculator2" "Calendar" "Clock" "FileManager" "OppoNote2" "OppoWeather2" "UPTsmService" "Music")
kept_apps=("OppoNote2" "OppoWeather2" "Photos")
#kept_apps=()

if [[ $super_extended == "true" ]] && [[ $pack_method == "stock" ]] && [[ -f build/baserom/images/reserve.img ]]; then
    rm -rf build/baserom/images/reserve.img
elif [[ $super_extended == "false" ]] && [[ $pack_method == "stock" ]] && [[ -f build/baserom/images/reserve.img ]]; then
    #extract_partition "${work_dir}/build/baserom/images/reserve.img" "${work_dir}/build/baserom/images/"
    #if [[ -f ext/del-app-ksu-module/system/product/app/* ]];then
    ##    rm -rf ext/del-app-ksu-module/system/product/app/*
    #fi
    #ext_moudle_app_folder="ext/del-app-ksu-module/system/product/app"
    for delapp in $(find build/portrom/images/ -maxdepth 3 -path "*/del-app/*" -type d);do
        
        app_name=$(basename "$delapp")

        # Check if the app is in kept_apps, skip if true
        if [[ " ${kept_apps[@]} " =~ " ${app_name} " ]] || is_protected_app "$app_name"; then
            echo "Skipping kept app: $app_name"
        continue
        fi
        #mv -fv $delapp ${ext_moudle_app_folder}/
        rm -rfv $delapp 
    done 

    for debloat_app in "${debloat_apps[@]}"; do
        debloat_remove "$debloat_app"
    done

    cp -rfv devices/common/via build/portrom/images/product/app/
elif [[ $super_extended == "false" ]] && [[ $base_product_model == "KB2000" ]] && [[ "$is_ab_device" == true ]];then
    for delapp in $(find build/portrom/images/ -maxdepth 3 -path "*/del-app/*" -type d ); do
        app_name=$(basename ${delapp})
        
        keep=false
        for kept_app in "${kept_apps[@]}"; do
            if [[ $app_name == *"$kept_app"* ]]; then
                keep=true
                break
            fi
        done
        
        if [[ $keep == false ]]; then
            debloat_apps+=("$app_name")
        fi

    done
    for debloat_app in "${debloat_apps[@]}"; do
        debloat_remove "$debloat_app"
    done
elif [[ $super_extended == "false" ]] && [[ $base_product_model == "KB200"* ]] && [[ "$is_ab_device" == true ]];then
    debloat_apps=("Facebook" "YTMusic" "GoogleHome" "GoogleOne" "Videos_del" "Drive_del" "ConsumerIRApp" "YouTube" "Gmail2" "Maps" "Wellbeing" "OPForum" "INOnePlusStore" "YTMusic_del" "ConsumerIRApp" "Meet")
    for debloat_app in "${debloat_apps[@]}"; do
        debloat_remove "$debloat_app"
    done
    
    #rm -rfv build/portrom/images/my_stock/del-app/*
elif [[ $super_extended == "false" ]] && [[ $base_product_model == "LE2101" ]];then
      debloat_apps=("Facebook" "YTMusic" "GoogleHome" "GoogleOne" "Videos_del" "Drive_del" "ConsumerIRApp" "YouTube" "Gmail2" "Maps" "Wellbeing" "OPForum" "INOnePlusStore" "YTMusic_del" "ConsumerIRApp" "Meet")
    for debloat_app in "${debloat_apps[@]}"; do
        debloat_remove "$debloat_app"
    done
  #rm -rfv build/portrom/images/my_stock/del-app/*
fi

debloat_apps=("Browser" "EAOnePlusStore" "OPBreathMode" "OPForum" "OPMemberShip" "Facebook-appmanager" "GoogleLens" "Meet" "clouddpc" "Facebook-installer" "Facebook-services" "GoogleFiles" "INOnePlusStore" "GoogleOdad" "PlayAutoInstallConfig_OnePlus" "RemoteControl" "ConsumerIRApp" "Facebook" "GoogleFindMyDevice" "GoogleFitbit" "GoogleHome" "GoogleOne" "InstagramStub" "Videos_del" "SearchSelector")
for debloat_app in "${debloat_apps[@]}"; do
        debloat_remove "$debloat_app"
done
    
rm -rf build/portrom/images/product/etc/auto-install*
rm -rf build/portrom/images/system/verity_key
rm -rf build/portrom/images/vendor/verity_key
rm -rf build/portrom/images/product/verity_key
rm -rf build/portrom/images/system/recovery-from-boot.p
rm -rf build/portrom/images/vendor/recovery-from-boot.p
rm -rf build/portrom/images/product/recovery-from-boot.p

# build.prop modification

sed -i "/ro.oplus.audio.*/d" build/portrom/images/my_product/build.prop

prepare_base_prop
add_prop_from_port

sparkle "📝  rewriting the props"
blue "Modifying build.prop"


#change the locale to English
export LC_ALL=en_US.UTF-8
buildDate=$(date -u +"%a %b %d %H:%M:%S UTC %Y")
buildUtc=$(date +%s)
for i in $(find build/portrom/images -type f -name "build.prop");do
    blue "modifying ${i}"
    # sed -i "s/ro.build.date=.*/ro.build.date=${buildDate}/g" ${i}
    # sed -i "s/ro.build.date.utc=.*/ro.build.date.utc=${buildUtc}/g" ${i}
    # sed -i "s/ro.odm.build.date=.*/ro.odm.build.date=${buildDate}/g" ${i}
    # sed -i "s/ro.odm.build.date.utc=.*/ro.odm.build.date.utc=${buildUtc}/g" ${i}
    # sed -i "s/ro.vendor.build.date=.*/ro.vendor.build.date=${buildDate}/g" ${i}
    # sed -i "s/ro.vendor.build.date.utc=.*/ro.vendor.build.date.utc=${buildUtc}/g" ${i}
    # sed -i "s/ro.system.build.date=.*/ro.system.build.date=${buildDate}/g" ${i}
    # sed -i "s/ro.system.build.date.utc=.*/ro.system.build.date.utc=${buildUtc}/g" ${i}
    # sed -i "s/ro.product.build.date=.*/ro.product.build.date=${buildDate}/g" ${i}
    # sed -i "s/ro.product.build.date.utc=.*/ro.product.build.date.utc=${buildUtc}/g" ${i}
    # sed -i "s/ro.system_ext.build.date=.*/ro.system_ext.build.date=${buildDate}/g" ${i}
    # sed -i "s/ro.system_ext.build.date.utc=.*/ro.system_ext.build.date.utc=${buildUtc}/g" ${i}
    sed -i "s/persist.sys.timezone=.*/persist.sys.timezone=Asia\/Shanghai/g" ${i}
    # globally replace device_code
    sed -i "s/$port_device_code/$base_device_code/g" ${i}
    sed -i "s/$port_product_model/$base_product_model/g" ${i}
    sed -i "s/$port_product_name/$base_product_name/g" ${i}
    sed -i "s/$port_my_product_type/$base_my_product_type/g" ${i}
    sed -i "s/$port_product_device/$base_product_device/g" ${i}
    # add build user info -- the Sabrina/ReVork stamp is a BrinaOS signature, so
    # only in --Brina mode; a clean port keeps the port ROM's own build user/host.
    if [[ $brina_mode == true ]]; then
        sed -i "s/ro.build.user=.*/ro.build.user=${build_user}/g" ${i}
        sed -i "s/ro.build.host=.*/ro.build.host=${build_host}/g" ${i}
    fi
    sed -i "s/ro.build.display.id=.*/ro.build.display.id=${target_display_id}/g" ${i}
    sed -i "s/ro.oplus.radio.global_regionlock.enabled=.*/ro.oplus.radio.global_regionlock.enabled=false/g" ${i}
    sed -i "s/persist.sys.radio.global_regionlock.allcheck=.*/persist.sys.radio.global_regionlock.allcheck=false/g" ${i}
    sed -i "s/ro.oplus.radio.checkservice=.*/ro.oplus.radio.checkservice=false/g" ${i}
    if [[ $portIsColorOSGlobal == true ]];then
        sed -i 's/=OnePlus[[:space:]]*$/=OPPO/' ${i}
    fi

done

sed -i "s/ro.vendor.oplus.market.name=.*/ro.vendor.oplus.market.name=${base_market_name}/g" build/portrom/images/my_product/etc/bruce/build.prop
sed -i "s/ro.vendor.oplus.market.enname=.*/ro.vendor.oplus.market.enname=${base_market_name}/g" build/portrom/images/my_product/etc/bruce/build.prop

remove_prop_v2 "persist.oplus.software.audio.right_volume_key"
remove_prop_v2 "persist.oplus.software.alertslider.location"


sed -i -e '$a\'$'\n''persist.adb.notify=0' build/portrom/images/system/system/build.prop

# RescueParty is what turns "system_server crashes" into "device bootloops at
# the boot animation". When system_server dies repeatedly it escalates until it
# reboots the device, so a port with a crashing framework never survives long
# enough to reach the launcher. Disabled, the framework simply restarts in place
# and the device stays usable and diagnosable.
#
# These MUST go in vendor/default.prop, not system/build.prop. The only build
# ever observed to reach the home screen carried them here; the builds that
# carried them in system/build.prop bootlooped. persist.* in build.prop is also
# the weaker position - it is a default that /data/property can override, and
# /data survives every flash.
# Debug props: ro.debuggable=1 and ro.secure=0 break Play Integrity, so banking
# apps and Google Wallet will refuse to run. Only inject them when explicitly
# requested via BRINA_DEBUG_BUILD=1, e.g.:
#     BRINA_DEBUG_BUILD=1 bash brina.sh …
# RescueParty disable is always safe and stays outside the gate.
for rescue_prop in persist.sys.disable_rescue ro.sys.rescue_level;do
    sed -i "/^${rescue_prop}=/d" build/portrom/images/vendor/default.prop
done
cat >> build/portrom/images/vendor/default.prop <<'EOF'
persist.sys.disable_rescue=true
ro.sys.rescue_level=0
EOF

if [[ "${BRINA_DEBUG_BUILD:-0}" == "1" ]];then
    blue "DEBUG BUILD: enabling unauthenticated adb and ro.debuggable (breaks Play Integrity)"
    for debug_prop in ro.adb.secure ro.debuggable ro.secure persist.sys.usb.config;do
        sed -i "/^${debug_prop}=/d" build/portrom/images/vendor/default.prop
    done
    cat >> build/portrom/images/vendor/default.prop <<'EOF'
ro.adb.secure=0
ro.debuggable=1
ro.secure=0
persist.sys.usb.config=adb
EOF
else
    blue "Release build: debug props left at stock values (Play Integrity safe)"
    # adb on from first boot (still needs the on-screen authorization, since
    # ro.adb.secure stays 1), so a hang at the logo can still be logcat'd.
    sed -i "/^persist.sys.usb.config=/d" build/portrom/images/vendor/default.prop
    echo "persist.sys.usb.config=mtp,adb" >> build/portrom/images/vendor/default.prop
fi

base_rom_density=$(grep "ro.sf.lcd_density" --include="*.prop" -r build/baserom/images/my_product | head -n 1 | cut -d "=" -f2)
[ -z ${base_rom_density} ] && base_rom_density=480

# if grep -q "ro.sf.lcd_density" build/portrom/images/my_product/build.prop ;then
#         sed -i "s/ro.sf.lcd_density=.*/ro.sf.lcd_density=${base_rom_density}/g" build/portrom/images/my_product/build.prop
# else
#         echo "ro.sf.lcd_density=${base_rom_density}" >> build/portrom/images/my_product/build.prop
# fi

# brand require lowercase 
if [[ ${base_vendor_brand,,} != ${port_vendor_brand,,} ]] && [[ $portIsColorOSGlobal == false ]];then
    # Global ColorOS needs to be Oppo brand or stuck on 
    sed -i "s/ro.oplus.image.system_ext.brand=.*/ro.oplus.image.system_ext.brand=${base_vendor_brand,,}/g" build/portrom/images/system_ext/etc/build.prop
fi

# fix bootloop
if [[ -f build/baserom/images/my_product/etc/extension/sys_game_manager_config.json ]];then
    cp -rf build/baserom/images/my_product/etc/extension/sys_game_manager_config.json build/portrom/images/my_product/etc/extension/
else
    rm -rf build/portrom/images/my_product/etc/extension/sys_game_manager_config.json
fi

if [[ ! -f build/baserom/images/my_product/etc/extension/sys_graphic_enhancement_config.json ]];then
    rm -rf build/portrom/images/my_product/etc/extension/sys_graphic_enhancement_config.json
else
    cp -rf build/baserom/images/my_product/etc/extension/sys_graphic_enhancement_config.json build/portrom/images/my_product/etc/extension/
fi

if [[ $(cat build/baserom/images/my_product/build.prop | grep "ro.oplus.audio.effect.type" | cut -d "=" -f 2) == "dolby" ]] ;then
   blue "Fix Dolby + App Specific volume adjustment for SM8250/SM8350"
    #cp $source_dolby_lib build/portrom/images/system_ext/lib64/
    cp build/baserom/images/my_product/etc/permissions/oplus.product.features_dolby_stereo.xml build/portrom/images/my_product/etc/permissions/oplus.product.features_dolby_stereo.xml
    unzip -o devices/common/dolby_fix.zip -d build/portrom/images/ 
fi

# Fix wechat/whatsapp volume isue
cp -rf build/baserom/images/my_product/etc/audio*.xml build/portrom/images/my_product/etc/
cp -rf build/baserom/images/my_product/etc/default_volume_tables.xml build/portrom/images/my_product/etc/
if [[ -d build/baserom/images/my_product/etc/breenospeech2 ]];then
    cp -rf build/baserom/images/my_product/etc/breenospeech2/* build/portrom/images/my_product/etc/breenospeech2/
fi
rm -rf build/portrom/images/my_product/etc/fusionlight_profile/*
cp -rf build/baserom/images/my_product/etc/fusionlight_profile/*  build/portrom/images/my_product/etc/fusionlight_profile/
# Fix game audio issue on 15.0.2 (13t)

blue "Applying ringtones and notification sounds fix"
if [[ -d devices/common/sounds-fix ]]; then
    cp -rf devices/common/sounds-fix/my_product/* build/portrom/images/my_product/
    cp -rf devices/common/sounds-fix/system/system_ext/* build/portrom/images/system_ext/
fi

sed -i "/persist.vendor.display.pxlw.iris_feature=.*/d" build/portrom/images/my_product/etc/bruce/build.prop


propfile="build/portrom/images/my_product/etc/bruce/build.prop"

if [[ $portIsColorOSGlobal == true ]]; then
    MODEL_MAGIC="CPH2659,BRAND:OPPO"
    MODEL_AIUNIT="CPH2659,BRAND:OPPO"

elif [[ $portIsOOS == true ]]; then
    MODEL_MAGIC="CPH2659,BRAND:OPPO"
    MODEL_AIUNIT="CPH2745,BRAND:OnePlus"

else
    MODEL_MAGIC="PLK110,BRAND:OnePlus"
    MODEL_AIUNIT="PLK110,BRAND:OnePlus"
fi

{
    echo "persist.oplus.prophook.com.oplus.ai.magicstudio=MODEL:${MODEL_MAGIC}"
    echo "persist.oplus.prophook.com.oplus.aiunit=MODEL:${MODEL_AIUNIT}"
} >> "$propfile"

if [[ $port_vendor_brand == "realme" ]];then
    echo "persist.oplus.prophook.com.coloros.smartsidebar=\"BRAND:realme\"" >> "$propfile"
fi
remove_prop_v2 "ro.oplus.resolution"
remove_prop_v2 "ro.oplus.display.wm_size_resolution_switch.support"
remove_prop_v2 "ro.density.screenzoom"
remove_prop_v2 "ro.oplus.resolution"
remove_prop_v2 "ro.oplus.density.qhd_default"
remove_prop_v2 "ro.oplus.density.fhd_default"
remove_prop_v2 "ro.oplus.key.actionbutton"
remove_prop_v2 "ro.oplus.audio.support.foldingmode"
remove_prop_v2 "ro.config.fold_disp"
remove_prop_v2 "persist.oplus.display.fold.support"

remove_prop_v2 "ro.vendor.mtk"
remove_prop_v2 "ro.oplus.mtk"
# OnePlus 8T: Fix OpSynergy crash 
remove_prop_v2 "persist.sys.oplus.wlan.atpc.qcom_use_iw"

remove_prop_v2 "ro.product.oplus.cpuinfo"
if [[ $base_android_version -lt 15 ]] && [[ $port_android_version -gt 15 ]];then
    remove_prop_v2 "ro.lcd.display.screen" 
    remove_prop_v2 "ro.display.brightness"
    remove_prop_v2 "ro.oplus.lcd.display"
    #remove_prop_v2 "ro.display.brightness.curve.name" force
fi

add_prop_v2 "ro.oplus.game.camera.support_1_0" "true"
add_prop_v2 "ro.oplus.audio.quiet_start" "true"

# The blur behind the ColorOS 16 camera panels. The camera asks for it per
# window, and without this the request is refused and the panels come out flat
# opaque instead of frosted. No port the toolkit builds carries the prop, so it
# goes in unconditionally rather than beside the 9-series glass UI patch further
# down - every 865/870/888 target can do the blur, they just are not asked to.
add_prop_v2 "oplus.camera.cross.window.blur.support" "true"
if [[ $portIsOOS == "true" ]];then
    remove_prop_v2 "ro.oplus.camera.quickshare.support" force
fi

if [[ $port_android_version -lt 16 ]];then

    if [[ $base_device_family == "OPSM8250" ]] || [[ $base_device_family == "OPSM8350" ]];then
        add_prop_v2 "persist.sys.oplus.anim_level" "2"
    else
        add_prop_v2 "persist.sys.oplus.anim_level" "1"
    fi
fi
add_prop_v2 "ro.sf.lcd_density" "${base_rom_density}"

cp -rf build/baserom/images/my_product/app/com.oplus.vulkanLayer build/portrom/images/my_product/app/
cp -rf build/baserom/images/my_product/app/com.oplus.gpudrivers.* build/portrom/images/my_product/app/

mkdir -p tmp/etc/permissions tmp/etc/extension
cp -fv build/portrom/images/my_product/etc/permissions/*.xml tmp/etc/permissions/
cp -fv build/portrom/images/my_product/etc/extension/*.xml tmp/etc/extension/
cp -rf build/baserom/images/my_product/etc/permissions/*.xml build/portrom/images/my_product/etc/permissions/
find tmp/etc/permissions/ -type f \( -name "multimedia*.xml" -o -name "*permissions*.xml" -o -name "*google*.xml"  -o -name "*configs*.xml" -o -name "*gsm*.xml" -o -name "feature_activity_preload.xml" -o -name "*gemini*.xml" -o -name "*gms*.xml" \) -exec cp -fv {} build/portrom/images/my_product/etc/permissions/ \;


if [[ $regionmark != "CN" ]];then
   for i in com.android.contacts com.android.incallui com.android.mms com.oplus.blacklistapp com.oplus.phonenoareainquire com.ted.number; do 
        sed -i "/$i/d" build/portrom/images/my_stock/etc/config/app_v2.xml
   done
fi

cp -rf build/baserom/images/my_product/etc/permissions/*.xml build/portrom/images/my_product/etc/permissions/
cp -rf build/baserom/images/my_product/etc/extension/*.xml build/portrom/images/my_product/etc/extension/
cp -rf  build/baserom/images/my_product/etc/refresh_rate_config.xml build/portrom/images/my_product/etc/refresh_rate_config.xml

#cp -rf build/baserom/images/my_product/etc/extension/*.xml build/portrom/images/my_product/etc/extension/

cp -rf  build/baserom/images/my_product/etc/sys_resolution_switch_config.xml build/portrom/images/my_product/etc/sys_resolution_switch_config.xml

cp -rf build/baserom/images/my_product/etc/permissions/com.oplus.sensor_config.xml build/portrom/images/my_product/etc/permissions/
# add_feature "com.android.systemui.support_media_show" build/portrom/images/my_product/etc/extension/com.oplus.app-features.xml

# Features Extension

oplus_features=(
    "oplus.software.directservice.finger_flashnotes_enable^Breeno Memory" 
    "oplus.software.support_quick_launchapp"  
    "oplus.software.support_blockable_animation" 
    "oplus.software.support.zoom.multi_mode" 
    #"oplus.software.radio.networkless_support^Networkless Chat" 
    #"oplus.software.display.ai_eyeprotect_v1_support^AI Eye Protect"
    "oplus.software.display.reduce_white_point^Reduce White Point"
    "oplus.software.audio.media_control"
    "oplus.software.support.zoom.open_wechat_mimi_program"
    "oplus.software.support.zoom.center_exit"
    "oplus.software.support.zoom.game_enter" 
    "oplus.software.coolex.support"
    "oplus.software.display.game.dapr_enable"
    "oplus.software.display.eyeprotect_game_support"
    "oplus.software.multi_app.volume.adjust.support^Multi Volume Adjust" 
    "oplus.software.systemui.navbar_pick_color^15.0.2.201 Added"
    "oplus.software.string_gc_support"
    "oplus.software.display.rgb_ball_support^Color Temp Adjust Ball"
    "oplus.software.camera_volume_quick_launch" #GT5Pro
    "oplus.software.display.intelligent_color_temperature_support"
    "oplus.software.display.oha_support"
    "oplus.software.display.smart_color_temperature_rhythm_health_support"
    "oplus.software.display.mura_enhance_brightness_support"
    "oplus.software.audio.assistant_volume_support"
    "oplus.software.audio.volume_default_adjust"
    "oplus.software.notification_alert_support_fifo"
    "oplus.software.game_scroff_act_preload"
    "oplus.software.display.game_dark_eyeprotect_support^Game Night Eye Protect"
    "oplus.software.systemui.navbar_pick_color^Nav bar color pick opt"
    "oplus.software.smart_sidebar_video_assistant^Sidebar Video Assistant"
    "oplus.video.audio.volume.enhancement^Video Volume Enhance" 
    "oplus.software.display.lux_small_debounce_expand_support"
    "oplus.hardware.display.no_bright_eyes_low_freq_strobe^Low Brightness Strobe"
    "oplus.software.audio.super_volume_4x^400% Super Volume"
    "oplus.software.radio.networkless_sms_support"
    "com.oplus.location.car_phone_connection"
   "oplus.software.display.enhance_brightness_with_uidimming^LocalHDR"
    "oplus.software.adaptive_smooth_animation^Shanhai Network Engine"
    "oplus.software.radio.ai_link_boost"
    "oplus.software.radio.ai_link_boost_notification"
    "oplus.software.radio.ai_link_boost_railway_notification"
    # "oplus.software.systemui.pin_task^Pin to Fluid Cloud"
    #   Do NOT re-enable on this donor. This flag only makes OplusLauncher show the
    #   "Pin to Live Alerts" menu entry; the pin itself is a ContentProvider call to
    #   content://com.oplus.card.server.systemui.provider/ with method oplus_pin_task,
    #   and nothing in the CPH2841 firmware implements that method — the literal exists
    #   only inside OplusLauncher.apk (the caller) across every partition. SystemUI's
    #   seeding plugin returns a bundle with no resultCode, Launcher logs
    #   "callCapsuleApi oplus_pin_task failed, result err. 0", and the app is left
    #   stranded as a floating mini window. Stock CPH2841 never declares this feature.
    #   Live Alerts themselves are unaffected — they run off support_fluid_entry.
    "oplus.software.radio.hfp_comm_shared_support^iPhone Connection"
    "oplus.hardware.display.motion_sickness^Motion Sickness Relief"
)

for oplus_feature in "${oplus_features[@]}"; do
    add_feature_v2 oplus_feature "$oplus_feature"
done

if [[ $vndk_version -gt 33 ]];then
 add_feature_v2 oplus_feature "oplus.software.radio.networkless_support^Networkless Chat"
fi
#add_feature "com.android.systemui.aod_notification_infor_text" build/portrom/images/my_product/etc/extension/com.oplus.app-features.xml
#add_feature 'com.oplus.mediacontroller.fluidConfig^^args=\"String:{&quot;statusbar_enable_default&quot;:1}' build/portrom/images/my_product/etc/extension/com.oplus.app-features.xml


app_features=(
    "os.personalization.flip.agile_window.enable"
    "os.personalization.wallpaper.live.ripple.enable"
    "com.oplus.infocollection.screen.recognition"
    "os.graphic.gallery.os15_secrecy^^args=\"boolean:true\""
    "com.coloros.colordirectservice.cm_enable^^args=\"boolean:true\""
    "com.oplus.exserviceui.feature_zoom_drag"
    "feature.hottouch.anim.support"
    "os.charge.settings.longchargeprotection.ai"
    "os.charge.settings.smartchargeswitch.open"
    "com.oplus.eyeprotect.ai_intelligent_eye_protect_support"
    "com.android.settings.network_access_permission"
    "os.charge.settings.batterysettings.batteryhealth^Battery Health"
    "com.oplus.mediaturbo.service"
    "com.oplus.mediaturbo.game_live^Live Assistant"
    "oplus.aod.wakebyclick.support^Click to Wake AOD"
    "com.oplus.screenrecorder.area_record^Area Screenshot^args=\"boolean:true\""
    "com.oplus.systemui.panoramic_aod.enable^^args=\"boolean:true\""
    "com.android.systemui.qs_deform_enable^^args=\"boolean:true\""
    "com.oplus.mediaturbo.tencent_meeting^Tencent Meeting^args=\"boolean:true\""
    "com.oplus.note.aigc.ai_rewrtie.support^AI Rewrite"
    #"feature.super_settings_smart_touch_v2.support^Smart Touch V2"
    "com.oplus.games.show_bypass_charging_when_gameapps^Bypass Charging^args=\"boolean:true\""
    "com.oplus.wallpapers.livephoto_wallpaper^^args=\"boolean:true\""
    "com.oplus.battery.autostart_limit_num^^args=\"String:8|10-16|15-24|20\""
    "com.android.launcher.recent_lock_limit_num^^args=\"String:8|10-16|15-24|20\""
    "com.oplus.battery.whitelist_vowifi^^args=\"boolean:true\""
    "com.oplus.battery.support.smart_refresh" # GT5Pro
    "com.oplus.battery.life.mode.notificate^^args=\"int:1\"" # 13T indicate if the device is support life mode 1.0:1 2.0:2 
    "feature.support.game.AI_PLAY" #GT5Pro
    "feature.support.game.AI_PLAY_version3" # GT5Pro

    "feature.super_app_alive.support_min_ram^^args=\"int:12\""
    "feature.super_app_alive.support_flag^^args=\"int:15\""
    "feature.super_alive_game.support^^args=\"int:1\""
    "feature.super_settings_smart_touch.support^Smart Touch V1"
    "com.android.launcher.folder_content_recommend_disable"
    "com.android.launcher.rm_disable_folder_footer_ad"
    "feature.support.game.ASSIST_KEY"
    "oplus.software.vibration_custom"
    "com.oplus.smartmediacontroller.lss_assistant_enable^Sidebar Audio Track Assistant"
    # "com.android.incallui.share_screen_and_touch_cmd_support^Screen Share" causes crash on OOS call
    "com.oplus.phonemanager.ai_voice_detect^Synthesized Voice^args=\"int:1\""
    "com.oplus.directservice.aitoolbox_enable^^args=\"boolean:true\""
    "com.coloros.support_gt_boost^^args=\"boolean:true\""
    "com.oplus.aicall.call_translate"
    "com.oplus.gesture.camera_space_gesture_support^Air Gestures" # Needs RM OplusGesture App
    "com.oplus.gesture.intelligent_perception"
    "com.oplus.dmp.aiask_enable^AI Search^args=\"int:1\""
    "os.graphic.gallery.photoeditor.aibesttake^AI Best Take^args=\"int:1\""
    "com.oplus.tips.os_recommend_page_index^New Feature Recommend^args=\"String:indexOS15_0_2_new\""
    "com.oplus.mediaturbo.transcoding^^args=\"boolean:true\""
    "com.android.launcher.app_advice_autoadd^^args=\"boolean:true\""
    "com.android.launcher.INDICATOR_BREENO_ENTRY_ENABLE^Breeno Indicator^args=\"boolean:true\""
    #ColorOS 16 new added
    # Live Alerts capsule feature. Read via AppFeatureProviderUtils->isFeatureSupport;
    # it is what Clock's TimerSeedlingHelper.j() logs as isCapsuleFeature, alongside
    # oplus.software.support_fluid_entry (isSeedlingFeature). Unrelated to app pinning —
    # see the oplus.software.systemui.pin_task note in oplus_features above.
    "com.oplus.software.support.mini_capsule^Live Alerts capsule^args=\"boolean:true\""
    "com.oplus.systemui.panoramic_aod.enable^AOD^args=\"boolean:true\""
    "oplus.software.disable_aod_all_day_mode^^args=\"boolean:false\""
    "com.oplus.systemui.panoramic_aod_all_day_default_open.enable^^args=\"boolean:true\""
    "com.oplus.systemui.panoramic_aod_all_day.enable^^args=\"boolean:true\""
    "oplus_keyguard_panoramic_aod_all_day_support^^args=\"boolean:true\""
    "com.oplus.securityguard.sample.feature_enable^Security Guard^args=\"boolean:true\""
    "com.oplus.aiwriter.input_entrance_enabled^^args=\"boolean:true\""
    "com.oplus.persona.card_datamining_support^^args=\"boolean:true\""
    "os.graphic.gallery.collage.livephoto^^args=\"boolean:true\""
    "com.android.systemui.qs_deform_enable^^args=\"boolean:true\""
    "com.oplus.wallpapers.ai_camera_movement^^args=\"boolean:true\""
    "com.oplus.wallpapers.livephoto_wallpaper_support_hdr^^args=\"boolean:true\""
    "com.oplus.wallpapers.livephoto_wallpaper_support_4k^^args=\"boolean:true\""
    "com.oplus.gallery3d.aihd_support"
    "os.graphic.gallery.collage.asset_bounds_break^Out of bounds^args=\"boolean:true\""
    "os.graphic.gallery.collage.livephoto^^args=\"boolean:true\""
)
for app_feature in "${app_features[@]}"; do
    add_feature_v2 app_feature "$app_feature"
done
add_feature_v2 permission_oplus_feature "oplus.software.game.cold.start.speedup.enable"
add_feature_v2 permission_feature "com.plus.press_power_botton_experiment"
add_feature_v2 permission_feature "oplus.video.hdr10_support"
add_feature_v2 permission_feature "oplus.video.hdr10plus_support"
add_feature_v2 permission_feature "oppo.display.screen.gloablehbm.support"
add_feature_v2 permission_feature "oppo.high.brightness.support"
add_feature_v2 permission_feature "oppo.multibits.dimming.support"
add_feature_v2 permission_feature "oplus.software.display.refreshrate_default_smart"
if [[ "${base_product_device}" == "OnePlus9Pro" ]] ;then
    add_feature_v2 app_feature "os.charge.settings.wirelesscharging.power^Set wireless charging wattage^args=\"int:50\"" "oplus.power.wirelesschgwhenwired.support" "com.oplus.battery.wireless.charging.notificate" "os.charge.settings.wirelesschargingcoil.position" "os.charge.settings.wirelesscharge.support"
elif [[ "${base_product_device}" == "OP4E3F" ]] || [[ "${base_product_device}" == "OP4E5D" ]];then
    add_feature_v2 app_feature "os.charge.settings.wirelesscharging.power^Set wireless charging wattage^args=\"int:30\"" "oplus.power.wirelesschgwhenwired.support" "com.oplus.battery.wireless.charging.notificate" "os.charge.settings.wirelesschargingcoil.position" "os.charge.settings.wirelesscharge.support"
else
  remove_feature "oplus.power.wirelesschgwhenwired.support"
  remove_feature "com.oplus.battery.wireless.charging.notificate"
  remove_feature "os.charge.settings.wirelesscharge.support"
  remove_feature "os.charge.settings.wirelesscharging.power"
  remove_feature "os.charge.settings.wirelesschargingcoil.position"
  remove_feature "oplus.power.onwirelesscharger.support"
fi

# Call recording restrictions
xmlstarlet ed -L -d '//app_feature[@name="com.android.incallui.support_call_record_prompt_mcc"]' build/portrom/images/my_stock/etc/extension/com.oplus.app-features.xml 

xmlstarlet ed -L -d '//app_feature[@name="com.android.incallui.hide_call_record_mcc"]' build/portrom/images/my_stock/etc/extension/com.oplus.app-features.xml 

#echo "ro.build.version.oplusrom=$ota_version" >> build/portrom/images/system/system/build.prop
#echo "oplus_hex_nv_id=$oplus_hex_nv_id" >> build/portrom/images/system/system/build.prop

if [[ $port_vendor_brand == "realme" ]];then
     unzip -o devices/common/ai_memory_16.zip -d build/portrom/images/
fi

aimemory_app=$(find build/portrom -type f -name "AIMemory.apk")

if [[ ! -f $aimemory_app ]]; then
    
    if [[ $regionmark == "CN" ]];then 
        unzip -o devices/common/ai_memory.zip -d build/portrom/images/
    else
         unzip -o devices/common/ai_memory_in/aimemory.zip -d build/portrom/images/
    fi
fi

for pkg in com.oplus.aimemory com.oplus.appbooster; do 
    if ! grep -q "<enable pkg=\"$pkg\"" build/portrom/images/my_product/etc/config/app_v2.xml;then
        sed -i "/<\/app>/i\  <enable pkg=\"$pkg\" priority=\"7\"/>" build/portrom/images/my_product/etc/config/app_v2.xml
    fi
done

if [[ ! -d build/portrom/images/my_product/etc/aisubsystem ]]; then
     if [[ $regionmark != "CN" ]];then 
         unzip -o devices/common/ai_memory_in/aisubsystem.zip -d build/portrom/images/
     fi
fi

if [[ -d devices/common/GTMode/overlay ]] && [[ $port_android_version != "16" ]];then
    #add_feature "oplus.software.support.gt.mode" build/portrom/images/my_product/etc/permissions/oplus.feature.android.xml
    add_feature_v2 oplus_feature "oplus.software.support.gt.mode^GT Mode" 
    add_feature_v2 app_feature "com.android.settings.device_rm^Realme device, required for GT Mode"
    #add_feature "com.oplus.battery.support.gt_open_gamecenter" build/portrom/images/my_product/etc/extension/com.oplus.app-features.xml
    if [[ $port_vendor_brand != "realme" ]];then
        cp -rfv devices/common/GTMode/overlay/* build/portrom/images/
    fi
fi

if [[ $port_vendor_brand == "realme" ]] && [[ $regionmark == "CN" ]] ;then
    add_feature_v2 oplus_feature "oplus.software.support.gt.mode^GT mode"
    add_feature_v2 app_feature "com.android.settings.device_rm^Realme device, required to show GT mode"
    add_feature_v2 app_feature "com.oplus.smartsidebar.space.roulette.support^AI Portal" \
            "com.oplus.smartsidebar.space.roulette.bootreg" \
            "com.coloros.support_gt_boost^^args=\"boolean:true\""
    add_feature_v2 permission_oplus_feature "oplus.software.aigc_global_drag" "oplus.software.smart_loop_drag"

    #temp
    #unzip -o devices/common/glassui_rui7.zip -d build/portrom/images/
fi

#echo "ro.surface_flinger.supports_background_blur=1" >> build/portrom/images/my_product/build.prop
#echo "ro.surface_flinger.media_panel_bg_blur=1" >> build/portrom/images/my_product/build.prop

# High Brightness Mode toggle switch
add_feature_v2 oplus_feature "oplus.software.display.manual_hbm.support"
add_prop_v2 "ro.oplus.display.sell_mode.max_normal_nit" "800"

add_feature "android.hardware.biometrics.face"  build/portrom/images/my_product/etc/permissions/android.hardware.fingerprint.xml


add_feature_v2 oplus_feature "oplus.software.display.smart_color_temperature_rhythm_health_support"

# Voice isolation
add_feature "oplus.hardware.audio.voice_isolation_support" build/portrom/images/my_product/etc/permissions/oplus.product.feature_multimedia_unique.xml
add_feature "oplus.hardware.audio.voice_denoise_support" build/portrom/images/my_product/etc/permissions/oplus.product.feature_multimedia_unique.xml

# Bypass charging
sed -i '/<\/extend_features>/i\
    <app_feature name="com.oplus.plc_charge.support">\
        <StringList args="true"/>\
    </app_feature>' build/portrom/images/my_product/etc/extension/com.oplus.app-features-ext-bruce.xml
add_feature_v2 app_feature "com.android.settings.device_rm^Realme device"
add_feature_v2  app_feature "com.oplus.fullscene_plc_charge.support^Full Scene Bypass Charging^args=\"boolean:true\""
# Alert slider
if grep -q "oplus.software.audio.alert_slider"  build/portrom/images/my_product/etc/permissions/* ;then
    add_feature "oplus.software.audio.alert_slider" build/portrom/images/my_product/etc/permissions/oplus.product.feature_multimedia_unique.xml
fi

remove_feature "oplus.software.display.wcg_2.0_support" # Fix soft reboot when switching color mode
remove_feature "oplus.software.display.origin_roundcorner_support"
remove_feature "oplus.software.vibration_ring_mute"
remove_feature  "oplus.software.vibration_alarm_clock"
remove_feature  "oplus.software.vibration_ringtone"
remove_feature  "oplus.software.vibration_threestage_key"
remove_feature "oppo.common.support.curved.display"
remove_feature "oplus.feature.largescreen"
remove_feature "oplus.feature.largescreen.land"
remove_feature "oplus.software.audio.audioeffect_support"
remove_feature "oplus.software.audio.audiox_support"
remove_feature "oppo.breeno.three.words.support"
remove_feature "oplus.software.vibrator_qcom_lmvibrator"
remove_feature "oplus.hardware.vibrator_style_switch"
remove_feature "oplus.software.vibrator_luxunvibrator"
remove_feature "oplus.software.palmprint_non_unify"
remove_feature "oplus.software.palmprint_v1"
remove_feature "oplus.software.palmprint"
remove_feature "com.android.settings.processor_detail_gen2"
remove_feature "com.android.settings.processor_detail"
#remove_feature "os.charge.settings.batterysettings.batteryhealth"
remove_feature "oplus.software.display.adfr_v32_hp"  # Fix OOS Breeno memory crash

remove_feature "com.oplus.battery.phoneusage.screenon.hide"

EUICC_GOOGLE=$(find build/portrom/images/ -name "EuiccGoogle" -type d )
if [[ -d $EUICC_GOOGLE ]];then
    rm -rfv $EUICC_GOOGLE
    remove_feature "android.hardware.telephony.euicc"
    remove_feature "oplus.software.radio.esim_support_sn220u"
    remove_feature "oplus.software.radio.esim_support"
    remove_feature "com.android.systemui.keyguard_support_esimcard"
fi

cp -rf  build/baserom/images/my_product/vendor/etc/* build/portrom/images/my_product/vendor/etc/

 # Camera
 if [[ $base_android_version -lt 33 ]];then
    cp -rf  build/baserom/images/my_product/etc/camera/* build/portrom/images/my_product/etc/camera
    old_camera_app=$(find build/baserom/images/my_product -type f -name "OnePlusCamera.apk")
    if [[ -f $old_camera_app ]];then
        cp -rfv $(dirname "$old_camera_app")* build/portrom/images/my_product/priv-app/
        if [ ! -d build/portrom/images/my_product/priv-app/etc/permissions/ ];then
            mkdir -p build/portrom/images/my_product/priv-app/etc/permissions/
        fi
        rm -rf build/portrom/images/my_product/product_overlay/framework/*
        cp -rf build/baserom/images/my_product/product_overlay/* build/portrom/images/my_product/product_overlay/
    #    find build/portrom/images/ -type f -name "*.prop" -exec  sed -i "s/ro.product.model=.*/ro.product.model=${base_market_name}/g" {} \;
    #   find build/portrom/images/ -type f -name "*.prop" -exec  grep "ro.product.model" {} \;
        cp -rfv  build/baserom/images/my_product/priv-app/etc/permissions/*   build/portrom/images/my_product/priv-app/etc/permissions/
        new_camera=$(find build/portrom/images/my_product -type f -name "OplusCamera.apk")
        if [[ -f $new_camera ]]; then
            rm -rfv $(dirname $new_camera)
        fi
        base_scanner_app=$(find build/baserom/images/ -type d -name "OcrScanner")                  
        target_scanner_app=$(find build/portrom/images/ -type d -name "OcrScanner")
        if [[ -n $base_scanner_app ]] && [[ -n $target_scanner_app ]];then
                blue "Replacing Stock OcrScanner"
            rm -rfv $target_scanner_app/*
            cp -rfv $base_scanner_app $target_scanner_app
        fi
    fi
else
    add_prop_v2 "ro.vendor.oplus.camera.isSupportExplorer" "1"
    base_oplus_camera_dir=$(find build/baserom/images/my_product -type d -name "OplusCamera")
    port_oplus_camera_dir=$(find build/portrom/images/my_product -type d -name "OplusCamera")


    if [[ -d "${base_oplus_camera_dir}" ]] && [[ -d "${port_oplus_camera_dir}" ]];then
        rm -rf "$port_oplus_camera_dir"/* 
        cp -rf "$base_oplus_camera_dir"/* "$port_oplus_camera_dir"/
        mkdir -p build/portrom/images/my_product/product_overlay/framework
        cp -rf build/baserom/images/my_product/product_overlay/framework/* build/portrom/images/my_product/product_overlay/framework/
    fi
 fi

# OSee (OcrScanner) takes its JPEG sizes from the logical back camera but has
# CameraX bind camera 0 with that exact size and no fallback. Where camera 0
# is not the logical camera (SM8350: id 5 lists 4096x3072, id 0 does not),
# every bind fails with "No available output size" and the preview is black.
# Allow the closest size instead. ColorOS refuses re-signed "oplus named"
# apps, and the del-app copy installs to /data where the APK is fully
# verified, so ship it as a system app in my_stock/app with the stock signing
# block, like SystemUI.
osee_apk=$(find build/portrom/images/my_stock/del-app/OcrScanner -maxdepth 1 -type f -name "OcrScanner.apk" -print -quit 2>/dev/null)
if [[ -f "${osee_apk}" ]] && \
   unzip -p "${osee_apk}" 'classes*.dex' 2>/dev/null | grep -aqF '[createCaptureResolutionSelector] target='; then
    blue "Fixing OSee camera preview (capture size fallback)"
    rm -rf tmp/OcrScanner tmp/OcrScanner.*.apk
    cp -p -- "${osee_apk}" tmp/OcrScanner.stock.apk || exit 1
    java -jar bin/apktool/APKEditor.jar d -f -i tmp/OcrScanner.stock.apk -o tmp/OcrScanner $extra_args || exit 1
    if python3 bin/patch_osee_capture_fallback.py tmp/OcrScanner; then
        java -jar bin/apktool/APKEditor.jar b -f -i tmp/OcrScanner -o tmp/OcrScanner.apkeditor.apk $extra_args || exit 1
        python3 bin/apk_swap_dex.py tmp/OcrScanner.stock.apk tmp/OcrScanner.apkeditor.apk tmp/OcrScanner.unaligned.apk || exit 1
        mkdir -p build/portrom/images/my_stock/app/OcrScanner
        otatools/bin/zipalign -f -p 4 tmp/OcrScanner.unaligned.apk build/portrom/images/my_stock/app/OcrScanner/OcrScanner.apk || exit 1
        python3 bin/apk_copy_sigblock.py tmp/OcrScanner.stock.apk build/portrom/images/my_stock/app/OcrScanner/OcrScanner.apk || error "Failed to restore OcrScanner signing block"
        rm -rf "$(dirname "${osee_apk}")"
    else
        yellow "OSee capture selector not found; keeping the stock OcrScanner"
    fi
    rm -rf tmp/OcrScanner tmp/OcrScanner.*.apk
fi

# Touch to share (O+ Connect / OPSynergy) only shows up when
# SecretKeyManager.isSecretKeySupport() gets the NFC tag AES key from the
# CryptoEng TA. Older base vendors (OOS14 SM8350) answer 10023 with no key,
# so the Settings entry is hidden ("TouchShare condition not met: Missing
# secret key"). The tag encryptor/decryptor already pass data through
# unencrypted when the key is null, so only the gate needs to go. Same
# dex-swap + stock signing block as OSee (re-signed oplus apps are refused).
synergy_apk=$(find build/portrom/images -path "*/priv-app/OPSynergy/OPSynergy.apk" -print -quit 2>/dev/null)
if [[ -f "${synergy_apk}" ]] && \
   unzip -p "${synergy_apk}" 'classes*.dex' 2>/dev/null | grep -aqF 'isSecretKeySupport not support, resultCode='; then
    blue "Enabling Touch to share without the CryptoEng NFC key"
    rm -rf tmp/OPSynergy tmp/OPSynergy.*.apk
    cp -p -- "${synergy_apk}" tmp/OPSynergy.stock.apk || exit 1
    java -jar bin/apktool/APKEditor.jar d -f -i tmp/OPSynergy.stock.apk -o tmp/OPSynergy $extra_args || exit 1
    synergy_smali=$(find tmp/OPSynergy -path "*/com/oplus/interconnect/nfc/data/protocol/security/SecretKeyManager.smali" -print -quit)
    if [[ -f "${synergy_smali}" ]] && python3 bin/patchmethod_v2.py "${synergy_smali}" isSecretKeySupport -return true; then
        java -jar bin/apktool/APKEditor.jar b -f -i tmp/OPSynergy -o tmp/OPSynergy.apkeditor.apk $extra_args || exit 1
        python3 bin/apk_swap_dex.py tmp/OPSynergy.stock.apk tmp/OPSynergy.apkeditor.apk tmp/OPSynergy.unaligned.apk || exit 1
        otatools/bin/zipalign -f -p 4 tmp/OPSynergy.unaligned.apk "${synergy_apk}" || exit 1
        python3 bin/apk_copy_sigblock.py tmp/OPSynergy.stock.apk "${synergy_apk}" || error "Failed to restore OPSynergy signing block"
        # prebuilt oat/vdex was compiled from the stock dex
        rm -rf "$(dirname "${synergy_apk}")/oat"
    else
        yellow "OPSynergy SecretKeyManager not found; Touch to share stays hidden"
    fi
    rm -rf tmp/OPSynergy tmp/OPSynergy.*.apk
fi

if [[ ${base_device_family} == "OPSM8250" ]]; then
  camera_optimize_file=$(find build/portrom/images/ -type f -name "sys_camera_optimize_config.xml")
  # Fix wechat /alipay scan crash issue
   if [[ -f $camera_optimize_file ]]; then
      rm -f $camera_optimize_file
   fi
fi

sourceOvoiceManagerService=$(find build/baserom/images/my_product -type d -name "OVoiceManagerService")
if [[ -d "$sourceOvoiceManagerService" ]];then
    targetOvoiceManagerService=$(find build/portrom/images/my_product -type d -name "OVoiceManagerService")
    if [[ -d "$targetOvoiceManagerService" ]];then
       # rm -rfv $targetOvoiceManagerService/* 
        cp -rfv $sourceOvoiceManagerService/* $targetOvoiceManagerService/
    else
        cp -rfv $sourceOvoiceManagerService build/portrom/images/my_product/priv-app/
    fi
fi

if [[ ${base_product_device} == "OnePlus8T" ]];then 
    # Voice_trigger for OnePlus 8T
    add_feature_v2 oplus_feature "oplus.software.audio.voice_wakeup_support^Legacy voice wakeup" "oplus.software.audio.voice_wakeup_3words_support"
    #add_feature "oplus.software.speechassist.oneshot.support" build/portrom/images/my_product/etc/extension/com.oplus.oplus-feature.xml
    unzip -o ${work_dir}/devices/common/voice_trigger_fix.zip -d ${work_dir}/build/portrom/images/
fi


cp -rf build/baserom/images/my_product/etc/Multimedia_*.xml build/portrom/images/my_product/etc/


if [[ -f "tmp/etc/permissions/multimedia_privapp-permissions-oplus.xml" ]];then
    cp -rfv tmp/etc/permissions/multimedia_*.xml build/portrom/images/my_product/etc/permissions/
fi



for file in $(find build/baserom/images/my_product/etc/ -type f -name "OVMS_*");do
    if [[ -f "$file" ]];then
        cp -rfv $file build/portrom/images/my_product/etc/
    fi
done
#fix chinese char
find build/portrom/images/config -type f -name "*file_contexts" \
        -exec perl -i -ne 'print if /^[\x00-\x7F]+$/' {} \;
#find build/portrom/images/config -type f -name "*file_contexts" -exec sed -i -E '/[\x{4e00}-\x{9fa5}]/d' {} \;

# bootanimation: always keep the portrom's own (never the baserom's - on an
# OOS baserom that put the OxygenOS animation on a ColorOS 17 port). Only
# brina_mode replaces it, below.

# BrinaOS boot animation. Replaces every copy in the tree rather than just the
# top one: the carrier subdirectories carry their own, so an ATT_MX or Telcel SIM
# would otherwise still boot OPPO. Regenerate the zips with
# devices/common/tools/mkboot.sh.
bootanim_dir=build/portrom/images/my_product/media/bootanimation
if [[ $brina_mode == true && -f devices/common/bootanimation.zip && -d $bootanim_dir ]]; then
    replaced=0
    while read -r zip; do
        case "$(basename "$zip")" in
            rbootanimation.zip) cp -f devices/common/rbootanimation.zip "$zip" ;;
            bootanimation.zip)  cp -f devices/common/bootanimation.zip  "$zip" ;;
        esac
        chmod 644 "$zip"
        replaced=$((replaced + 1))
    done < <(find "$bootanim_dir" -name "*bootanimation.zip")
    blue "BrinaOS boot animation installed (${replaced} copies)"
fi

rm -rf build/portrom/images/my_product/media/quickboot
cp -rf build/baserom/images/my_product/media/quickboot build/portrom/images/my_product/media/
if [[ -f devices/common/wallpaper.zip ]] && [[ "$portIsColorOSGlobal" == "false" ]] && [[ "$portIsOOS" == "false" ]] && [[ "$port_android_version" -lt 16 ]];then
    unzip -o devices/common/wallpaper.zip -d build/portrom/images
 fi   

rm -rf build/portrom/images/my_product/res/*
cp -rf build/baserom/images/my_product/res/* build/portrom/images/my_product/res/

#rm -rf build/portrom/images/my_product/vendor/*
cp -rf build/baserom/images/my_product/vendor/* build/portrom/images/my_product/vendor/
rm -rf  build/portrom/images/my_product/overlay/*display*[0-9]*.apk
for overlay in $(find build/baserom/images/ -type f -name "*${base_my_product_type}*".apk);do
    cp -rf $overlay build/portrom/images/my_product/overlay/
done

super_computing=$(find build/portrom/images/my_product -name "string_super_computing*")
if [[ ! -f $super_computing && -d devices/common/super_computing ]];then
    cp -rf devices/common/super_computing/* build/portrom/images/my_product/etc/
fi

baseCarrierConfigOverlay=$(find build/baserom/images/ -type f -name "CarrierConfigOverlay*.apk")
portCarrierConfigOverlay=$(find build/portrom/images/ -type f -name "CarrierConfigOverlay*.apk")
if [ -f "${baseCarrierConfigOverlay}" ] && [ -f "${portCarrierConfigOverlay}" ];then
    blue "Replacing [CarrierConfigOverlay.apk]"
    rm -rf ${portCarrierConfigOverlay}
    cp -rf ${baseCarrierConfigOverlay} $(dirname ${portCarrierConfigOverlay})
else
    cp -rf ${baseCarrierConfigOverlay} build/portrom/images/my_product/overlay/
fi



#add_feature "oplus.software.display.eyeprotect_paper_texture_support" build/portrom/images/my_product/etc/extension/com.oplus.oplus-feature.xml

add_feature "oplus.software.display.reduce_brightness_rm" build/portrom/images/my_product/etc/permissions/oplus.product.feature_multimedia_unique.xml
add_feature "oplus.software.display.reduce_brightness_rm_manual" build/portrom/images/my_product/etc/permissions/oplus.product.feature_multimedia_unique.xml

add_feature "oplus.software.display.brightness_memory_rm" build/portrom/images/my_product/etc/permissions/oplus.product.feature_multimedia_unique.xml
add_feature "oplus.software.display.sec_max_brightness_rm" build/portrom/images/my_product/etc/permissions/oplus.product.feature_multimedia_unique.xml

{
    echo "# Added properties"
    echo "persist.lowbrightnessthreshold=0"
    echo "persist.sys.renderengine.maxLuminance=500"

    echo "ro.oplus.display.peak.brightness.duration_time=15"
    echo "ro.oplus.display.peak.brightness.effect_interval_time=1800000"
    echo "ro.oplus.display.peak.brightness.effect_times_every_day=2"
    echo "ro.display.brightness.thread.priority=true"
    echo "# Speaker clean"
    echo "ro.oplus.audio.speaker_clean=true"
    echo "ro.vendor.oplus.radio.use_nitz_name=true"
    # FIXME A16 crash with AndroidRuntime:     at com.android.server.display.feature.panel.OplusFeatureDCBacklight.applyApolloDCMode(OplusFeatureDCBacklight.java:300)
    #echo "persist.brightness.apollo=1"

} >> build/portrom/images/my_product/etc/bruce/build.prop

if [[ ${base_product_device} == "OnePlus8Pro" ]] ;then 
    if [[ ${port_android_version} -gt 15 ]];then
            {
    echo "# OnePlus8Pro removed properties"
    echo "ro.display.brightness.hbm_xs="
    echo "ro.display.brightness.hbm_xs_min="
    echo "ro.display.brightness.hbm_xs_max="
    echo "ro.oplus.display.brightness.xs="
    echo "ro.oplus.display.brightness.ys="
    echo "ro.oplus.display.brightness.hbm_ys="
    echo "ro.oplus.display.brightness.default_brightness="
    echo "ro.oplus.display.brightness.normal_max_brightness="
    echo "ro.oplus.display.brightness.max_brightness="
    echo "ro.oplus.display.brightness.normal_min_brightness="
    echo "ro.oplus.display.brightness.min_light_in_dnm="
    echo "ro.oplus.display.brightness.smooth="
    echo "ro.display.brightness.mode.exp.per_20="
    echo "ro.vendor.display.AIRefreshRate.brightness="
    echo "ro.oplus.display.dwb.threshold="
    echo "ro.oplus.display.dynamic.dither="
    echo "persist.oplus.display.initskipconfig="

} >> build/portrom/images/my_product/etc/bruce/build.prop
    fi
fi

 if [[ $regionmark == "CN" ]];then
     echo "ro.oplus.display.brightness.min_settings.rm=1,1,25,4.0,0" >> build/portrom/images/my_product/etc/bruce/build.prop
 fi


if [[ -d build/baserom/images/my_product/etc/vibrator ]];then
    rm -rfv build/portrom/images/my_product/etc/vibrator
    cp -rfv build/baserom/images/my_product/etc/vibrator build/portrom/images/my_product/etc/
fi


if [[ $base_device_family == "OPSM8350" ]] && [[ -f devices/common/aon_fix_sm8350.zip ]];then
    rm -rfv build/portrom/images/my_product/overlay/aon*.apk
    unzip -o devices/common/aon_fix_sm8350.zip -d build/portrom/images/

elif [[ $base_device_family == "OPSM8250" ]] && [[ -f devices/common/aon_fix_sm8250.zip ]];then
    rm -rfv build/portrom/images/my_product/overlay/aon*.apk
    unzip -o devices/common/aon_fix_sm8250.zip -d build/portrom/images/
else

    sourceAONService=$(find build/baserom/images/my_product -type d -name "AONService")

    if [[ -d "$sourceAONService" ]];then
        targetAONService=$(find build/portrom/images/my_product -type d -name "AONService")
        if [[ -d "$targetAONService" ]];then
            rm -rfv $targetAONService/* 
            cp -rfv $sourceAONService/* $targetAONService/
        else
            cp -rfv $sourceAONService build/portrom/images/my_product/app/
        fi
        
        add_feature "oplus.software.aon_pay_qrcode_enable" build/portrom/images/my_product/etc/extension/com.oplus.oplus-feature.xml
        remove_feature "oplus.software.aon_sensorhub_enable" 

    fi
    if ! compgen -G "build/baserom/images/my_product/overlay/aon*.apk" >/dev/null && [[ $regionmark == "CN" ]];then
        rm -rfv build/portrom/images/my_product/overlay/aon*.apk
    fi
fi
# Realme Air Gestures CN Only
if [[ -f devices/common/realme_gesture.zip ]] && [[ $port_vendor_brand != "realme" ]] && [[ $port_android_version -lt "16" ]];then
    unzip -o devices/common/realme_gesture.zip -d build/portrom/images/
    sed -i "s/ro.camera.privileged.3rdpartyApp=.*/ro.camera.privileged.3rdpartyApp=com.aiunit.aon\;com.oplus.gesture\;/g" build/portrom/images/my_stock/build.prop
fi

# High Performance Outdoor Mode
add_prop_v2 "ro.oplus.ridermode.support_feature_switch" "11"

# Unlock WeChat Moments Live Photo
cp -rf build/portrom/images/system_ext/etc/Multimedia_Daemon_List.xml  tmp/

xmlstarlet ed -u '//wechat-livephoto/name[text()="com.tencent.mm"]/following-sibling::attribute[1]' -v "all" tmp/Multimedia_Daemon_List.xml > build/portrom/images/system_ext/etc/Multimedia_Daemon_List.xml

# Fix atfwd@2.0.policy 
atfwd_policy_file=$(find build/portrom/images/vendor/ -name "atfwd@2.0.policy" -print -quit)

if [ -n "$atfwd_policy_file" ]; then
  echo "Found policy file: $atfwd_policy_file"
  for prop in getid gettid setpriority; do
    if ! grep -q "${prop}: 1" "$atfwd_policy_file"; then
      echo "${prop}: 1" >> "$atfwd_policy_file"
    else
      blue "⚙️  Already contains ${prop}: 1"
    fi
  done
else
  blue "❌ No atfwd@2.0.policy found."
fi

if  [[ "${base_product_device}" == "OnePlus9Pro" ]] ||[[ "${base_product_device}" == "OnePlus9" ]];then
    # Torch brightness slider. Level 3 is the camera HAL's own torch brightness.
    # The SM8350 camera HAL cannot set levels: see bin/patch_torch_strength.py.
    if python3 bin/patch_torch_strength.py build/portrom/images; then
        cp -f devices/common/torch/libbrinatorch.so build/portrom/images/odm/lib64/ || exit 1
        chmod 644 build/portrom/images/odm/lib64/libbrinatorch.so
        torch_config=build/portrom/images/odm/etc/camera/CameraHWConfiguration.config
        grep -q '^\[FeatureTorch\]' "${torch_config}" || \
            echo -e "\n[FeatureTorch]\n    isSupportTorchStrengthLevel = TRUE\n    maxStrengthLevel = 4\n    defaultStrengthLevel = 3\n " >> "${torch_config}"
        blue "Torch: adjustable brightness enabled"
    else
        yellow "Torch: camera libraries differ, brightness stays fixed"
    fi
fi

# Camera glass UI for the 9 Pro is patched at the very END of the run, in the
# "Camera glass UI" block just above "packing it all up". It has to be the last
# thing to touch the odm tree — see the note there.

if [[ ${port_android_version} == 16 ]] && [[ ${base_android_version} -lt 15 ]];then
    rm -rf build/portrom/images/system_ext/priv-app/com.qualcomm.location
    #remove_feature "oplus.software.display.dcbacklight_support" force
    if [[ -f  devices/common/nfc_fix_a16_v2.zip ]];then
    rm -rf build/portrom/images/system/system/priv-app/NfcNci/*
    unzip -o devices/common/nfc_fix_a16_v2.zip -d ${work_dir}/build/portrom/images/
    fi
    if [[ $regionmark == "CN" ]];then
    unzip -o devices/common/wifi_fix_a16.zip -d ${work_dir}/build/portrom/images/
    rm -rf build/portrom/images/system/system/apex/com.google.android.wifi*.apex
    fi
    if [[ ${port_oplusrom_version} == "16.0.1" ]] && [[ $regionmark != "CN" ]] ;then
        unzip -o devices/common/oos_1601_fix.zip -d build/portrom/images/
    fi

    if [[ -f build/portrom/images/my_product/cust/CN/etc/power_profile/power_profile.xml ]];then
        cp -rf build/portrom/images/odm/etc/power_profile/power_profile.xml build/portrom/images/my_product/cust/CN/etc/power_profile/
    fi

    #camera fix
    echo "vendor.audio.c2.preferred=true" >> build/portrom/images/vendor/build.prop
    echo "vendor.audio.hdr.record.enable=false" >> build/portrom/images/vendor/build.prop
    if [[ $base_product_device == "OP4E3F" ]];then
        # Fix Find X3 Pro brightness
        sed -i "/ro.oplus.display.brightness.apollo*/d" build/portrom/images/my_product/build.prop
        sed -i "/persist.brightness.apollo/d" build/portrom/images/my_product/build.prop
        rm -rf build/portrom/images/my_product/vendor/etc/display_apollo_list.xml
    fi
fi

# Patch vendor file-contexts used both at runtime and by mkfs.erofs.  The
# generic contextpatch.py pass later rebuilds the generated config from the
# extracted tree, so the recursive compatibility rules are re-applied after
# that pass in the repack loop below as well.
a17_patch_vendor_context_file() {
    local a17_contexts_file="$1"
    local a17_backup_file="$2"
    local a17_tmp_file="${a17_contexts_file}.a17.$$"

    [[ -f "${a17_contexts_file}" ]] || return 2
    if [[ ! -e "${a17_backup_file}" ]];then
        mkdir -p "$(dirname "${a17_backup_file}")" || return 1
        cp -p "${a17_contexts_file}" "${a17_backup_file}" || return 1
    fi

    # Keep explicit overlay APK entries compatible with Android 17's
    # vendor_overlay_file type.  The recursive rule below covers any other
    # vendor overlay files introduced by the port.
    if ! awk '
        BEGIN {
            count = split("FrameworksResTarget_Vendor SecureElementResTarget_Vendor WifiResMainlineTarget WifiResMainlineTarget_spf WifiResTarget WifiResTarget_spf", names, " ");
        }
        {
            for (i = 1; i <= count; ++i) {
                if (index($0, "/vendor/overlay/" names[i]) == 1)
                    sub(/u:object_r:vendor_file:s0[[:space:]]*$/, "u:object_r:vendor_overlay_file:s0");
            }
            print;
        }
    ' "${a17_contexts_file}" > "${a17_tmp_file}";then
        rm -f "${a17_tmp_file}"
        return 1
    fi
    mv -f "${a17_tmp_file}" "${a17_contexts_file}" || {
        rm -f "${a17_tmp_file}"
        return 1
    }

    grep -Fq '/vendor/overlay(/.*)? u:object_r:vendor_overlay_file:s0' "${a17_contexts_file}" || \
        printf '%s\n' '/vendor/overlay(/.*)? u:object_r:vendor_overlay_file:s0' >> "${a17_contexts_file}" || return 1
    grep -Eq '^/dev/ion[[:space:]]' "${a17_contexts_file}" || \
        printf '%s\n' '/dev/ion u:object_r:ion_device:s0' >> "${a17_contexts_file}" || return 1
    grep -Fq '/vendor/overlay(/.*)? u:object_r:vendor_overlay_file:s0' "${a17_contexts_file}" && \
        grep -Eq '^/dev/ion[[:space:]]+u:object_r:ion_device:s0$' "${a17_contexts_file}"
}

# Android 17 + legacy vendor post-boot compatibility fixes.
# 1. Restore the 30.0 SELinux compatibility mapping needed by first-stage init
#    when an Android 11 vendor (SM8250/SM8350) is combined with A17 system.
# 2. Allow renameat2 in qspm seccomp policy so qspmhal does not die with SIGSYS.
# 3. Bridge the legacy /vendor/ueventd.rc through /vendor/etc/ueventd.rc,
#    which is imported by the Android 17 platform ueventd rules.
# 4. Set config_wifiChannelUtilizationOverrideEnabled to true in the Oplus
#    Wi-Fi RRO, avoiding the radioStats NPE.
# 5. Label vendor overlays and /dev/ion for enforcing-mode Android 17 policy.
if [[ ${port_android_version} == 17 ]];then
    sparkle "🍒  Android 17 on a legacy vendor -- bed chem, but make it boot"
    mkdir -p build/diagnostics/a17-compat/originals

    # SELinux 30.0 mapping: only copy from trusted assets, never rename the
    # Android 17 31.0 mapping to 30.0.
    selinux_map_source="${PORT_SELINUX_MAP_SOURCE:-devices/common/selinux_mapping/android11_vendor}"
    if [[ ! -d ${selinux_map_source}/system ]];then
        error "Missing trusted SELinux 30.0 mapping source: ${selinux_map_source}"
        exit 1
    fi
    for map_part in system system_ext product;do
        source_map_dir="${selinux_map_source}/${map_part}"
        case ${map_part} in
            system) target_map_dir="build/portrom/images/system/system/etc/selinux/mapping" ;;
            system_ext|product) target_map_dir="build/portrom/images/${map_part}/etc/selinux/mapping" ;;
        esac
        mkdir -p "${target_map_dir}"
        for map_file in 30.0.cil 30.0.compat.cil;do
            source_map_file="${source_map_dir}/${map_file}"
            target_map_file="${target_map_dir}/${map_file}"
            [[ ${map_part} != "system" && ${map_file} == "30.0.compat.cil" ]] && continue
            if [[ -s "${target_map_file}" ]] && grep -Eq '^\((type|typeattribute|typeattributeset|expandtypeattribute|roletype|allow|neverallow)[[:space:]]' "${target_map_file}";then
                blue "Keeping existing valid ${map_part}/${map_file}"
                continue
            fi
            if [[ ! -f "${source_map_file}" ]] || ! grep -Eq '^\((type|typeattribute|typeattributeset|expandtypeattribute|roletype|allow|neverallow)[[:space:]]' "${source_map_file}";then
                error "Invalid SELinux mapping source: ${source_map_file}"
                exit 1
            fi
            [[ -f "${target_map_file}" ]] && cp -p "${target_map_file}" "build/diagnostics/a17-compat/originals/${map_part}-${map_file}"
            cp -p "${source_map_file}" "${target_map_file}"
            green "Installed ${map_part}/${map_file} -- SELinux and the old vendor are talking again"
        done
    done

    # ueventd compatibility: Android 17's system/etc/ueventd.rc imports
    # /vendor/etc/ueventd.rc, while the Android 11 SM8250 vendor keeps the
    # actual rules at /vendor/ueventd.rc.  Without this bridge, the legacy
    # device-node permissions and firmware_directories rules are skipped.
    a17_vendor_ueventd_legacy="build/portrom/images/vendor/ueventd.rc"
    a17_vendor_ueventd_compat="build/portrom/images/vendor/etc/ueventd.rc"
    if [[ -f "${a17_vendor_ueventd_legacy}" ]];then
        a17_install_ueventd=true
        if [[ -f "${a17_vendor_ueventd_compat}" ]];then
            if grep -Eq '^[[:space:]]*import[[:space:]]+/vendor/ueventd\.rc[[:space:]]*$' "${a17_vendor_ueventd_compat}";then
                a17_install_ueventd=false
                green "Vendor ueventd compatibility bridge already exists"
            else
                a17_vendor_ueventd_size=$(wc -c < "${a17_vendor_ueventd_compat}")
                # Do not replace a complete modern vendor ueventd file.  Only
                # replace the old empty/short stub with the import bridge.
                if [[ ${a17_vendor_ueventd_size} -gt 1024 ]];then
                    a17_install_ueventd=false
                    yellow "Keeping existing complete vendor/etc/ueventd.rc (${a17_vendor_ueventd_size} bytes)"
                fi
            fi
        fi
        if [[ ${a17_install_ueventd} == true ]];then
            a17_ueventd_backup="build/diagnostics/a17-compat/originals/vendor-ueventd.rc"
            [[ -f "${a17_vendor_ueventd_compat}" && -f "${a17_ueventd_backup}" ]] || \
                { [[ -f "${a17_vendor_ueventd_compat}" ]] && cp -p "${a17_vendor_ueventd_compat}" "${a17_ueventd_backup}"; }
            mkdir -p "$(dirname "${a17_vendor_ueventd_compat}")"
            printf '%s\n' \
                '# Android 17 reads vendor uevent rules from /vendor/etc/ueventd.rc.' \
                '# Import the legacy vendor layout used by this Android 11 device image.' \
                'import /vendor/ueventd.rc' > "${a17_vendor_ueventd_compat}"
            chmod 0644 "${a17_vendor_ueventd_compat}"
            if ! grep -Eq '^import /vendor/ueventd\.rc$' "${a17_vendor_ueventd_compat}";then
                error "Failed to install vendor ueventd compatibility bridge"
                exit 1
            fi
            green "ueventd bridge in place -- old vendor, new tricks"
        fi
    else
        yellow "Legacy vendor/ueventd.rc is missing; skipping the ueventd bridge"
    fi

    # SELinux file contexts: the generated vendor config is consumed by
    # mkfs.erofs, while the runtime copy is used by restorecon/servicemanager.
    a17_vendor_contexts="build/portrom/images/config/vendor_file_contexts"
    a17_vendor_runtime_contexts="build/portrom/images/vendor/etc/selinux/vendor_file_contexts"
    if [[ ! -f "${a17_vendor_contexts}" ]];then
        error "vendor_file_contexts is missing; cannot fix Android 17 SELinux labels"
        exit 1
    fi
    if ! a17_patch_vendor_context_file "${a17_vendor_contexts}" \
        "build/diagnostics/a17-compat/originals/vendor-file-contexts";then
        error "Failed to patch vendor_file_contexts"
        exit 1
    fi
    if [[ -f "${a17_vendor_runtime_contexts}" ]];then
        if ! a17_patch_vendor_context_file "${a17_vendor_runtime_contexts}" \
            "build/diagnostics/a17-compat/originals/vendor-runtime-file-contexts";then
            error "Failed to patch runtime vendor_file_contexts"
            exit 1
        fi
    else
        yellow "Runtime vendor_file_contexts is absent; skipping runtime label patch"
    fi

    # qspm seccomp: add renameat2 after the existing renameat rule (or at end).
    qspm_policy="build/portrom/images/vendor/etc/seccomp_policy/qspm.policy"
    if [[ -f "${qspm_policy}" ]];then
        [[ -f build/diagnostics/a17-compat/originals/qspm.policy ]] || cp -p "${qspm_policy}" build/diagnostics/a17-compat/originals/qspm.policy
        if ! grep -qxF "renameat2: 1" "${qspm_policy}";then
            if grep -qxF "renameat: 1" "${qspm_policy}";then
                sed -i '/^renameat: 1$/a renameat2: 1' "${qspm_policy}"
            else
                echo "renameat2: 1" >> "${qspm_policy}"
            fi
        fi
        [[ $(grep -cFx "renameat2: 1" "${qspm_policy}") -eq 1 ]] || { error "Invalid renameat2 rule count in qspm.policy"; exit 1; }
        green "qspm allows renameat2 -- no more SIGSYS heartbreak"
    else
        yellow "qspm.policy not found; skipping qspm fix"
    fi

    # Wi-Fi RRO: rebuild only when both framework resources and the RRO exist.
    wifi_rro="build/portrom/images/system_ext/overlay/OplusWifiResource.apk"
    framework_res="build/portrom/images/system/system/framework/framework-res.apk"
    oplus_framework_res="build/portrom/images/system_ext/framework/oplus-framework-res.apk"
    if [[ -f "${wifi_rro}" ]] && [[ -f "${framework_res}" ]] && [[ -f "${oplus_framework_res}" ]];then
        [[ -f build/diagnostics/a17-compat/originals/OplusWifiResource.apk ]] || cp -p "${wifi_rro}" build/diagnostics/a17-compat/originals/OplusWifiResource.apk
        if otatools/bin/aapt2 dump resources "${wifi_rro}" 2>/dev/null | awk '/bool\/config_wifiChannelUtilizationOverrideEnabled/{seen=1;next} seen && /^[[:space:]]*resource /{exit} seen && /^[[:space:]]*\(\)[[:space:]]+true[[:space:]]*$/{found=1;exit} END{exit(found?0:1)}';then
            blue "OplusWifiResource.apk already compatible"
        else
            a17_tmp=$(mktemp -d "${TMPDIR:-tmp}/a17-wifi.XXXXXX")
            mkdir -p "${a17_tmp}/framework"
            java -jar bin/apktool/apktool_3.0.3.jar if -p "${a17_tmp}/framework" "${framework_res}" || { error "Failed to install framework-res"; exit 1; }
            java -jar bin/apktool/apktool_3.0.3.jar if -p "${a17_tmp}/framework" "${oplus_framework_res}" || { error "Failed to install oplus-framework-res"; exit 1; }
            java -jar bin/apktool/apktool_3.0.3.jar d -f -p "${a17_tmp}/framework" -o "${a17_tmp}/OplusWifiResource" "${wifi_rro}" || { error "Failed to decode OplusWifiResource"; exit 1; }
            bool_file=$(grep -R -l --include="bools.xml" "config_wifiChannelUtilizationOverrideEnabled" "${a17_tmp}/OplusWifiResource/res" 2>/dev/null | head -n 1)
            [[ -n "${bool_file}" ]] || { error "RRO bool config_wifiChannelUtilizationOverrideEnabled not found"; exit 1; }
            sed -E -i 's#(<bool[[:space:]]+name="config_wifiChannelUtilizationOverrideEnabled">)[^<]*(</bool>)#\1true\2#' "${bool_file}"
            grep -Eq '<bool[[:space:]]+name="config_wifiChannelUtilizationOverrideEnabled">true</bool>' "${bool_file}" || { error "Failed to set Wi-Fi bool"; exit 1; }
            java -jar bin/apktool/apktool_3.0.3.jar b -f -p "${a17_tmp}/framework" -o "${a17_tmp}/OplusWifiResource-unsigned.apk" "${a17_tmp}/OplusWifiResource" || { error "Failed to rebuild OplusWifiResource"; exit 1; }
            otatools/bin/apksigner sign --in "${a17_tmp}/OplusWifiResource-unsigned.apk" --out "${a17_tmp}/OplusWifiResource-signed.apk" --key otatools/key/testkey.pk8 --cert otatools/key/testkey.x509.pem --v1-signing-enabled true --v2-signing-enabled true --v3-signing-enabled true || { error "Failed to sign OplusWifiResource"; exit 1; }
            otatools/bin/apksigner verify --verbose "${a17_tmp}/OplusWifiResource-signed.apk" || { error "Signature verification failed"; exit 1; }
            cp -p "${a17_tmp}/OplusWifiResource-signed.apk" "${wifi_rro}"
            green "OplusWifiResource.apk rebuilt and signed -- Wi-Fi is short n' sweet again"
            rm -rf "${a17_tmp}"
        fi
    else
        yellow "Missing RRO or framework resources; skipping Wi-Fi RRO fix"
    fi

    # init.rc: Android 17 calls into things a legacy vendor doesn't ship.
    #  - init_dev_config runs ${ro.vendor.init_dev_config.path}; with the
    #    property unset there is nothing to exec, so drop the exec_start and
    #    the service.
    #  - ioscheduler_switch runs /vendor/bin/ioscheduler_switch.sh, which old
    #    vendors don't have.
    # Each is only disabled when the vendor really lacks it.
    a17_init_rc="build/portrom/images/system/system/etc/init/hw/init.rc"
    if [[ -f "${a17_init_rc}" ]];then
        if ! grep -rqs "^ro.vendor.init_dev_config.path=" build/portrom/images/vendor build/portrom/images/odm --include="*.prop";then
            sed -i -E \
                -e 's/^([[:space:]]*)exec_start init_dev_config$/\1# exec_start init_dev_config (no init_dev_config on legacy vendor)/' \
                -e '/^service init_dev_config /,/^$/{/^$/!s/^/# /}' \
                "${a17_init_rc}"
            grep -Eq '^[[:space:]]*exec_start init_dev_config$' "${a17_init_rc}" && { error "Failed to disable init_dev_config"; exit 1; }
            green "init_dev_config disabled -- the vendor never set its path"
        fi
        if [[ ! -f build/portrom/images/vendor/bin/ioscheduler_switch.sh ]];then
            sed -i -E \
                -e 's/^([[:space:]]*)start ioscheduler_switch$/\1# start ioscheduler_switch (script missing on legacy vendor)/' \
                -e '/^service ioscheduler_switch /,/^$/{/^$/!s/^/# /}' \
                "${a17_init_rc}"
            grep -Eq '^[[:space:]]*start ioscheduler_switch$' "${a17_init_rc}" && { error "Failed to disable ioscheduler_switch"; exit 1; }
            green "ioscheduler_switch disabled -- vendor has no ioscheduler_switch.sh"
        fi
    fi

    # Boot control: A17 vold refuses HIDL IBootControl <= 1.1 ("not marking slot
    # as successful"), so on a vendor without the AIDL HAL every boot eats one
    # of the 7 retries and the phone drops to the bootloader with the slot
    # marked unbootable. Mark the boot successful with a HIDL bootctl instead.
    # It is labelled update_verifier_exec: as plain system_file init never ran
    # it, even with SELinux permissive (no domain to switch to; slot _b was
    # still unmarked after many boots on the 9 Pro and fell back to the empty
    # _a). init then switches to update_verifier, which platform policy already
    # lets use the boot HAL (hal_bootctl_client); no denials on device.
    if ! grep -rhs -A2 'format="aidl"' build/portrom/images/vendor/etc/vintf build/portrom/images/odm/etc/vintf 2>/dev/null | grep -q "android.hardware.boot";then
        cp -f devices/common/a17_bootctl/bootctl_hidl build/portrom/images/system/system/bin/bootctl_hidl
        chmod 755 build/portrom/images/system/system/bin/bootctl_hidl
        cp -f devices/common/a17_bootctl/brina_mark_boot.rc build/portrom/images/system/system/etc/init/brina_mark_boot.rc
        a17_fc="build/portrom/images/config/system_file_contexts"
        a17_fs="build/portrom/images/config/system_fs_config"
        sed -i '/^\/system\/system\/bin\/bootctl_hidl /d' ${a17_fc}
        echo '/system/system/bin/bootctl_hidl u:object_r:update_verifier_exec:s0' >> ${a17_fc}
        grep -q '^/system/system/etc/init/brina_mark_boot\\.rc ' ${a17_fc} || echo '/system/system/etc/init/brina_mark_boot\.rc u:object_r:system_file:s0' >> ${a17_fc}
        grep -q '^system/system/bin/bootctl_hidl ' ${a17_fs} || echo 'system/system/bin/bootctl_hidl 0 2000 0755' >> ${a17_fs}
        grep -q '^system/system/etc/init/brina_mark_boot.rc ' ${a17_fs} || echo 'system/system/etc/init/brina_mark_boot.rc 0 0 0644' >> ${a17_fs}
        green "HIDL-only boot HAL: boots are marked successful by bootctl_hidl"
    fi

    # Camera APS (black preview): libAPSClient-jni's loadAPSLib() only takes the
    # working "java reflect" path when BOTH /system_ext/lib/ and /system_ext/lib64/
    # libHeifWinBufExchg-jni.so exist (it access()es the 32-bit one first).
    # Otherwise it dlopens libHeifEncoderWrapper.so/libNativeWinBuffExchange.so
    # from the camera's isolated /product namespace, which can't load their
    # private deps (libstagefright, libui), APS never starts and the preview
    # stays black. 64-bit-only portroms (OnePlus 15 EEA) have no lib/ copy:
    # add the 32-bit one (from CN ColorOS 17; only its existence is checked).
    a17_heif64="build/portrom/images/system_ext/lib64/libHeifWinBufExchg-jni.so"
    a17_heif32="build/portrom/images/system_ext/lib/libHeifWinBufExchg-jni.so"
    if [[ -f "${a17_heif64}" && ! -f "${a17_heif32}" ]];then
        mkdir -p build/portrom/images/system_ext/lib
        cp -f devices/common/a17_camera/libHeifWinBufExchg-jni.so "${a17_heif32}"
        a17_fc="build/portrom/images/config/system_ext_file_contexts"
        a17_fs="build/portrom/images/config/system_ext_fs_config"
        grep -q '^/system_ext/lib ' ${a17_fc} || echo '/system_ext/lib u:object_r:system_lib_file:s0' >> ${a17_fc}
        grep -q '^/system_ext/lib/libHeifWinBufExchg-jni\\.so ' ${a17_fc} || echo '/system_ext/lib/libHeifWinBufExchg-jni\.so u:object_r:system_lib_file:s0' >> ${a17_fc}
        grep -q '^system_ext/lib ' ${a17_fs} || echo 'system_ext/lib 0 0 0755' >> ${a17_fs}
        grep -q '^system_ext/lib/libHeifWinBufExchg-jni.so ' ${a17_fs} || echo 'system_ext/lib/libHeifWinBufExchg-jni.so 0 0 0644' >> ${a17_fs}
        green "Camera APS: added 32-bit libHeifWinBufExchg-jni.so (fixes black preview)"
    fi

    # Video recording ("hold longer for video", nothing recorded): the legacy
    # vendor's media_codecs.xml includes the OMX.google software codec lists
    # before the Codec2 ones, so MediaRecorder picks OMX.google.aac.encoder.
    # Android 17 no longer ships the OMX software codecs -> "ACodec: Unexpected
    # nullptr for codec information" -> "Failed to create audio encoder".
    # Every OMX.google codec there has a c2.android equivalent carrying it as
    # an alias, so drop those includes.
    # traced (perfetto) on Android 17 opens an AF_VSOCK socket; the 5.4 kernel
    # has no vsock ("Failed to create vsock://-1:2010 (errno: 97)"), so traced
    # dies and init restarts it every 5 s forever (constant background churn,
    # adds to UI lag). Keep it off by default; perfetto.rc only starts traced
    # on persist.traced.enable=1.
    a17_sys_prop="build/portrom/images/system/system/build.prop"
    if [[ -f "${a17_sys_prop}" ]];then
        sed -i '/^persist.traced.enable=/d' "${a17_sys_prop}"
        echo "persist.traced.enable=0" >> "${a17_sys_prop}"
        green "traced disabled (no vsock in the 5.4 kernel -> 5 s crash loop)"
    fi

    # Video recording: with qcom.hw.aac.encoder / vendor.audio.hw.aac.encoder
    # true, OPlus's StagefrightRecorder creates OMX.qcom.audio.encoder.aac by
    # name. No media_codecs xml declares it, and Android 17's ACodec refuses a
    # codec without list info ("Unexpected nullptr for codec information" ->
    # "Failed to create audio encoder"), so every recording fails. With both
    # false it uses the listed Codec2 AAC encoder.
    for a17_aac_prop in build/portrom/images/vendor/build.prop build/portrom/images/system/system/build.prop;do
        [[ -f "${a17_aac_prop}" ]] || continue
        sed -i -E 's/^(qcom\.hw\.aac\.encoder|vendor\.audio\.hw\.aac\.encoder)=.*/\1=false/' "${a17_aac_prop}"
    done
    green "HW AAC encoder props off (fixes video recording)"

    a17_codecs_xml="build/portrom/images/vendor/etc/media_codecs.xml"
    if [[ -f "${a17_codecs_xml}" ]] && ! find build/portrom/images/system/system/lib64 -name 'libstagefright_soft_aacenc.so' 2>/dev/null | grep -q .;then
        if grep -qE 'Include href="media_codecs_(google_audio|google_telephony|vendor_audio)\.xml"' "${a17_codecs_xml}";then
            sed -i -E '/Include href="media_codecs_(google_audio|google_telephony|vendor_audio)\.xml"/d' "${a17_codecs_xml}"
            green "media_codecs.xml: dropped OMX.google software codec lists (fixes video recording)"
        fi
    fi

    # qspmhal: libupdateprof.qti.so waits forever (AServiceManager_waitForService)
    # for an AIDL vendor.qti.qspmhal that legacy vendors never register; they
    # only have the HIDL @1.0. system_server's display thread hangs at
    # boot-complete, the Watchdog kills it and the UI soft-reboots every ~2 min.
    # Switch the import to checkService so the library falls back to HIDL.
    a17_vendor_aidl_qspm=$(grep -rhs -A2 'format="aidl"' build/portrom/images/vendor/etc/vintf build/portrom/images/odm/etc/vintf 2>/dev/null | grep -c "vendor.qti.qspmhal")
    # libtrigger-handler.so does the same wait (system_server logs "Waited one
    # second for vendor.qti.qspmhal.IQspmhal/default" ~35x per boot) before its
    # own HIDL fallback.
    if [[ "${a17_vendor_aidl_qspm}" == "0" ]];then
        for a17_qspm_lib in libupdateprof.qti.so libtrigger-handler.so;do
            a17_qspm_path="build/portrom/images/system_ext/lib64/${a17_qspm_lib}"
            [[ -f "${a17_qspm_path}" ]] || continue
            grep -qa "qspmhal" "${a17_qspm_path}" || continue
            python3 bin/patch_qspm_waitforservice.py "${a17_qspm_path}" || { error "Failed to patch ${a17_qspm_lib}"; exit 1; }
            green "${a17_qspm_lib} falls back to the HIDL qspmhal -- no more waiting on the AIDL one"
        done
    fi

    # Hotspot: netd spawns dnsmasq with POSIX_SPAWN_CLOEXEC_DEFAULT, which the
    # A17 bionic implements with close_range(CLOSE_RANGE_CLOEXEC) and no
    # fallback. The 4.19/5.4 kernels of these SoCs lack close_range, so the
    # child exits 127 before exec, netd gets "Broken pipe" on setDnsForwarders
    # and Tethering turns the hotspot off ~1.5 s after it starts. Drop the flag.
    a17_netd="build/portrom/images/system/system/bin/netd"
    if [[ -f "${a17_netd}" ]];then
        [[ -f build/diagnostics/a17-compat/originals/netd ]] || cp -p "${a17_netd}" build/diagnostics/a17-compat/originals/netd
        python3 bin/patch_netd_spawn_cloexec.py "${a17_netd}"
        case $? in
            0) green "netd spawns dnsmasq without close_range -- hotspot stays up" ;;
            2) yellow "netd does not use posix_spawnattr_setflags, hotspot patch not needed" ;;
            *) error "Failed to patch netd for the hotspot"; exit 1 ;;
        esac
    fi
fi

# apexd only scans /system, /system_ext, /product, /vendor and /odm apex dirs.
# ColorOS 17 CN ships the camera as /my_product/apex/com.oplus.camera.app.apex,
# which never activates on the port, so the Camera app is missing. Move such
# APEXes to /system_ext/apex (the my_product image shrinks by the same size).
port_apexd="build/portrom/images/system/system/bin/apexd"
if [[ -d build/portrom/images/my_product/apex && -f "${port_apexd}" ]] && ! grep -qa "/my_product/apex" "${port_apexd}";then
    for myp_apex in build/portrom/images/my_product/apex/*.apex build/portrom/images/my_product/apex/*.capex;do
        [[ -f "${myp_apex}" ]] || continue
        mkdir -p build/portrom/images/system_ext/apex
        if [[ -e build/portrom/images/system_ext/apex/$(basename "${myp_apex}") ]];then
            yellow "$(basename "${myp_apex}") already in /system_ext/apex, dropping the /my_product copy"
            rm -f "${myp_apex}"
        else
            mv -f "${myp_apex}" build/portrom/images/system_ext/apex/
            green "Moved $(basename "${myp_apex}") from /my_product/apex to /system_ext/apex (apexd never scans my_product)"
        fi
    done
fi

# Nothing in /my_product/overlay is ever installed on the port: the ROM's
# my_product overlayfs merges app, priv-app, lib, lib64, etc/permissions and
# framework into /product, but not overlay. GmsConfigOverlayCommonCN is what
# lists Google WebView as a provider, so without it "Current WebView package is
# null" and GMS / Google sign-in crash with MissingWebViewPackageException.
# Verified on device: the same APK in /product/overlay fixes it. Move the
# device-independent GMS / Oplus config overlays there (the donor-project ones,
# e.g. *.25825.apk, stay put).
#
# The region's own overlays in my_product/cust/<regionmark>/overlay (and its
# <regionmark>-* variants, e.g. EUEX-ALL-CUST) must not stay there either: the
# zygote fd allowlist in libandroid_runtime only takes the stock overlay dirs
# (/my_product/overlay, /product/overlay, ...), so once system_server's fork
# finds one of them open it aborts with "Not allowlisted (70):
# /my_product/cust/EUEX/overlay/GmsConfigOverlaySearchSelector/...apk" and the
# phone reboots a few seconds into the boot animation (EEA 17.0.1.203, seen on
# device). Move them into my_product/overlay first, so the loop below carries
# the GMS / Oplus config ones on to /product/overlay; a variant's copy of an
# overlay already moved is dropped when it is the same file.
if [[ -n ${regionmark} ]];then
    for cust_overlay in build/portrom/images/my_product/cust/${regionmark}/overlay build/portrom/images/my_product/cust/${regionmark}-*/overlay;do
        [[ -d ${cust_overlay} ]] || continue
        for cust_dir in "${cust_overlay}"/*/;do
            cust_name=$(basename "${cust_dir}")
            if [[ -e build/portrom/images/my_product/overlay/${cust_name} ]];then
                if diff -rq "${cust_dir}" "build/portrom/images/my_product/overlay/${cust_name}" >/dev/null;then
                    rm -rf "${cust_dir}"
                else
                    yellow "Region overlay ${cust_name} differs from the one in my_product/overlay, keeping the first"
                    rm -rf "${cust_dir}"
                fi
                continue
            fi
            mv -f "${cust_dir%/}" build/portrom/images/my_product/overlay/
            green "Region overlay ${cust_name} moved out of $(dirname "${cust_overlay#build/portrom/images/}") (zygote allowlist)"
        done
        rmdir "${cust_overlay}" 2>/dev/null || true
    done
fi
mkdir -p build/portrom/images/product/overlay
# Also the AI config overlays (OplusAiConfigOverlayCircleToSearch sets
# config_defaultContextualSearchPackageName: without it system_server never
# starts the contextual_search service and Circle to Search does nothing) and
# SystemUI's fingerprint animation styles (category.systemui.fingerprint.anim.*,
# what Settings' fingerprint animation picker lists). Verified on device.
for my_overlay_apk in $(find build/portrom/images/my_product/overlay -type f \( -name "*Gms*Overlay*.apk" -o -name "OplusConfigOverlay*.apk" -o -name "OplusAiConfigOverlay*.apk" -o -name "SystemUIFingerprintRes_*.apk" \) 2>/dev/null);do
    if [[ -e build/portrom/images/product/overlay/$(basename "${my_overlay_apk}") ]];then
        yellow "Overlay $(basename "${my_overlay_apk}") already in /product/overlay, skipping"
        continue
    fi
    mv -f "${my_overlay_apk}" build/portrom/images/product/overlay/
    rmdir "$(dirname "${my_overlay_apk}")" 2>/dev/null || true
    green "Overlay $(basename "${my_overlay_apk}") moved to /product/overlay (my_product/overlay is never scanned)"
done

# OplusCamera links the optional shared library com.oplus.camera.unit.sdk, whose
# jars land in /product/framework (from my_product/product_overlay/framework), but
# nothing registers them, so the camera dies with missing classes
# (NoClassDefFoundError CameraAdapterUtils). The file has to go in
# my_product/product_overlay/etc/permissions: that is what ends up in
# /product/etc/permissions; my_product/etc/permissions is never read.
# Verified on device. Skipped when a file there already registers the SDK.
camera_sdk_fw=build/portrom/images/my_product/product_overlay/framework
camera_sdk_perm=build/portrom/images/my_product/product_overlay/etc/permissions
if [[ -f ${camera_sdk_fw}/com.oplus.camera.unit.sdk.jar ]] && \
   ! grep -rqsE 'name *= *"com\.oplus\.camera\.unit\.sdk" *file *= *"/product/framework/' ${camera_sdk_perm} build/portrom/images/product/etc/permissions;then
    mkdir -p ${camera_sdk_perm}
    {
        echo '<?xml version="1.0" encoding="utf-8"?>'
        echo '<permissions>'
        if [[ -f ${camera_sdk_fw}/com.oplus.camera.unit.sdk.adapter.jar ]];then
            echo '    <library name="com.oplus.camera.unit.sdk.adapter" file="/product/framework/com.oplus.camera.unit.sdk.adapter.jar" />'
            echo '    <library name="com.oplus.camera.unit.sdk" file="/product/framework/com.oplus.camera.unit.sdk.jar" dependency="com.oplus.camera.unit.sdk.adapter" />'
            echo '    <library name="com.oppo.camera.unit.sdk" file="/product/framework/com.oplus.camera.unit.sdk.jar" dependency="com.oplus.camera.unit.sdk.adapter" />'
        else
            echo '    <library name="com.oplus.camera.unit.sdk" file="/product/framework/com.oplus.camera.unit.sdk.jar" />'
            echo '    <library name="com.oppo.camera.unit.sdk" file="/product/framework/com.oplus.camera.unit.sdk.jar" />'
        fi
        [[ -f build/portrom/images/system_ext/framework/androidx.camera.extensions.impl.jar ]] && \
            echo '    <library name="androidx.camera.extensions.impl" file="/system_ext/framework/androidx.camera.extensions.impl.jar" />'
        echo '</permissions>'
    } > ${camera_sdk_perm}/com.oplus.camera.unit.sdk.xml
    rm -f build/portrom/images/my_product/etc/permissions/com.oplus.camera.unit.sdk.xml
    green "Camera: registered the com.oplus.camera.unit.sdk shared libraries"
fi

if [[ -f devices/common/hdr_fix.zip ]] && [[ $base_android_version -le 14 ]];then
    unzip -o devices/common/hdr_fix.zip -d build/portrom/images/
    echo "persist.sys.feature.uhdr.support=true" >> build/portrom/images/my_product/etc/bruce/build.prop
fi


# Custom replacements


# Devices/device_code/overlay follows the image directory structure, can replace targets directly.

if [[ -d "devices/common/overlay" ]]; then
    cp -rfv  devices/common/overlay/* build/portrom/images/
fi

if [[ -d "devices/${base_product_device}/overlay" ]]; then
    cp -rfv  devices/${base_product_device}/overlay/* build/portrom/images/
else
    yellow "devices/${base_product_device}/overlay not found" 
fi

if [[ -f "devices/${base_product_device}/odm_selinux_fix_a16.zip" ]] && [[ $port_android_version == 16 || $port_android_version == 17 ]]; then
    unzip -o devices/${base_product_device}/odm_selinux_fix_a16.zip -d ${work_dir}/build/portrom/images/
fi

sparkle "💄  module dress-up"

# Modules. Descriptors are sourced by add_module (caffeine.sh), which fetches
# files.zip + script.sh from ${module_repo}. A module can instead be kept in the
# tree at devices/<device>/module_files/<module_name>/{script.sh,files/} — if that
# folder exists it is used as-is and nothing is downloaded.
#
# Note their module_required_android_version / module_requires_experimental fields
# do nothing: add_module skips with `continue`, which bash refuses outside a loop
# in the same function, so every descriptor here always runs.

# OnePlus 9 on Android 17: Camera 7.0 replaces the 5.0/6.0 app modules, whose
# older camera and CameraUnit files must not be mixed into it.
skip_old_camera_module() {
    [[ ${base_product_device} == "OnePlus9" ]] && [[ ${port_android_version} -ge 17 ]] && \
        [[ $(basename "$1") == Camera-[56].0-fixes-COS.sh ]]
}
for module in devices/${base_product_device}/modules/*.sh; do
    add_module $module
done

if [[ $portIsOOS == true ]]; then
    # From ColorOS 16 / OxygenOS 16 on, both branches ship the same camera stack,
    # so the ColorOS 6.0 fixes are what an OxygenOS 16 port needs too — modules/oos
    # only carries the 5.0 (Android 15) set. Run the cos modules instead of the oos
    # ones rather than as well: they both replace my_product/app/OplusCamera and the
    # CameraUnit jars, so applying both just downloads one camera to overwrite it
    # with another.
    if [[ ${port_android_version} -ge 16 ]]; then
        for module in devices/${base_product_device}/modules/cos/*.sh; do
            skip_old_camera_module $module && continue
            add_module $module
        done
    else
        for module in devices/${base_product_device}/modules/oos/*.sh; do
            add_module $module
        done
    fi
fi
if [[ $portIsColorOS == true ]]; then
    for module in devices/${base_product_device}/modules/cos/*.sh; do
        skip_old_camera_module $module && continue
        add_module $module
    done
fi
if [[ $portIsColorOSGlobal == true ]]; then
    for module in devices/${base_product_device}/modules/cos-global/*.sh; do
        add_module $module
    done
fi
if [[ $portIsRealmeUI == true ]]; then
    for module in devices/${base_product_device}/modules/rui/*.sh; do
        add_module $module
    done
fi

# ── Feather Engine: smoothness & performance tuning (SM8250 / SM8350) ────────
source devices/common/feather/feather.sh
apply_feather_engine "${base_device_family}" "${base_product_device}" "${base_product_model}"

# -- Hotspot 5 GHz on HIDL Wi-Fi HAL <= 1.4 vendors (CN and global) ------------
# getUsableChannels() only exists from android.hardware.wifi@1.5. The port's
# WifiResCommon overlays turn on config_wifiSoftApDynamicCountryCodeUpdateSupported,
# which makes the framework build the SoftAP channel list from it: on a 1.4 HAL
# SupportedChannelListIn5g is empty. ColorOS's own check
# (OplusSoftapP2pBandControl.canUseSoftap5GBand -> WifiManager.getAllowedChannels
# for SAP) fails the same way, so OplusWifiManager.isSoftap5GSupported() is false
# and Settings hides the 5 GHz band. Base OOS14 leaves the overlay flag off.
wifi_vintf=$(grep -rl "<name>android.hardware.wifi</name>" build/portrom/images/vendor/etc/vintf 2>/dev/null | head -1)
if [[ -n ${wifi_vintf} ]] && grep -A3 "<name>android.hardware.wifi</name>" ${wifi_vintf} | grep -qE "<version>1\.[0-4]</version>";then
    blue "Wi-Fi HAL $(grep -A3 '<name>android.hardware.wifi</name>' ${wifi_vintf} | grep -oE '1\.[0-9]') (no getUsableChannels): fixing hotspot 5 GHz"
    for wifi_ov in build/portrom/images/product/overlay/WifiResCommon_Sys.apk build/portrom/images/product/overlay/WifiResCommonMainline_Sys.apk;do
        [[ -f ${wifi_ov} ]] || continue
        cp -f ${wifi_ov} tmp/$(basename ${wifi_ov}).stock
        # Also keep ACS off DFS channels: the overlay allows them, hostapd then
        # picks e.g. ch52 and sits in a silent 60 s radar CAC, and many clients
        # won't join a DFS-channel AP at all, so 5 GHz looks broken.
        if python3 bin/arsc_set_bool.py ${wifi_ov} config_wifiSoftApDynamicCountryCodeUpdateSupported false && \
           python3 bin/arsc_set_bool.py ${wifi_ov} config_wifiSoftapAcsIncludeDfs false;then
            python3 bin/apk_copy_sigblock.py tmp/$(basename ${wifi_ov}).stock ${wifi_ov} || error "Failed to restore $(basename ${wifi_ov}) signing block"
        else
            cp -f tmp/$(basename ${wifi_ov}).stock ${wifi_ov}
        fi
        rm -f tmp/$(basename ${wifi_ov}).stock
    done
    targetOplusWifiService=$(find build/portrom/images/system_ext/framework -maxdepth 1 -name "oplus-wifi-service.jar" | head -1)
    if [[ -f ${targetOplusWifiService} ]];then
        rm -rf tmp/OplusWifiService
        java -jar bin/apktool/APKEditor.jar d -f -i ${targetOplusWifiService} -o tmp/OplusWifiService >/dev/null
        targetSmali=$(find tmp/OplusWifiService -type f -name "OplusSoftapP2pBandControl.smali" | head -1)
        if [[ -f ${targetSmali} ]];then
            # Return true AND set oplus.softap.band like the stock method does when
            # 5 GHz is allowed: a bare "return true" shows the 5 GHz option in
            # Settings but the hotspot still comes up on 2.4 GHz.
            python3 - "${targetSmali}" <<'PYEOF'
import re, sys
p = sys.argv[1]; s = open(p).read()
body = """.method public final canUseSoftap5GBand()Z
    .locals 2
    const-string v0, "oplus.softap.band"
    const-string v1, "5Gband1orband4"
    invoke-static {v0, v1}, Landroid/os/SystemProperties;->set(Ljava/lang/String;Ljava/lang/String;)V
    const/4 v0, 0x1
    return v0
.end method"""
s, n = re.subn(r"\.method public final canUseSoftap5GBand\(\)Z.*?\.end method", lambda m: body, s, flags=re.S)
if n != 1: sys.exit("canUseSoftap5GBand not found")
open(p, "w").write(s)
PYEOF
            java -jar bin/apktool/APKEditor.jar b -f -i tmp/OplusWifiService -o tmp/oplus-wifi-service.jar >/dev/null \
                && cp -f tmp/oplus-wifi-service.jar ${targetOplusWifiService} \
                && rm -f build/portrom/images/system_ext/framework/oat/*/oplus-wifi-service.{odex,vdex}* \
                && green "oplus-wifi-service: canUseSoftap5GBand -> true (oplus.softap.band=5Gband1orband4)"
        else
            yellow "OplusSoftapP2pBandControl.smali not found, Settings may still hide hotspot 5 GHz"
        fi
        rm -rf tmp/OplusWifiService tmp/oplus-wifi-service.jar
    fi
    unset wifi_ov targetOplusWifiService
fi
unset wifi_vintf

# -- ColorOS 17 CN on HIDL-era vendors (OnePlus 9 Pro etc.) -------------------
# Global COS17 gets different patches; these were found on PYB110 17.0.2.301 CN.
if [[ "${port_oplusrom_version%%.*}" == "17" ]] && [[ $regionmark == "CN" ]];then
    # Battery: the port's my_product power_profile is the donor's (9000 mAh),
    # and it overrides odm, so Settings showed 9000 instead of the base 4500.
    # Use the base device's odm power_profile everywhere my_product has one.
    if [[ -f build/portrom/images/odm/etc/power_profile/power_profile.xml ]];then
        for pp in build/portrom/images/my_product/etc/power_profile/power_profile.xml \
                  build/portrom/images/my_product/cust/CN/etc/power_profile/power_profile.xml;do
            [[ -f $pp ]] && cp -f build/portrom/images/odm/etc/power_profile/power_profile.xml $pp
        done
        blue "COS17 CN: power_profile battery.capacity from odm ($(grep -o 'battery.capacity">[0-9]*' build/portrom/images/odm/etc/power_profile/power_profile.xml | grep -o '[0-9]*$') mAh)"
    fi

    # Location: COS17's com.qualcomm.location only talks to the AIDL
    # vendor.qti.gnss.ILocAidlGnss. A vendor with only the HIDL GNSS HAL
    # (android.hardware.gnss@2.1-service-qti) makes it crash-loop with
    # "gnssService is null!", and every death of its IzatService binder throws
    # DeadObjectException inside system_server's IZatManager (unguarded) ->
    # FATAL EXCEPTION IN SYSTEM PROCESS -> soft reboot. The base ROM's app
    # still has the HIDL paths. It gets the port's platform signing block:
    # with the base key, INTERACT_ACROSS_USERS_FULL is denied and it crashes.
    loc_app=system_ext/priv-app/com.qualcomm.location
    loc_xml=system_ext/etc/permissions/privapp-permissions-com.qualcomm.location.xml
    if ls build/portrom/images/vendor/etc/init/android.hardware.gnss@*-service-qti.rc >/dev/null 2>&1 \
        && [[ -f build/baserom/images/${loc_app}/com.qualcomm.location.apk ]] \
        && [[ -f build/portrom/images/${loc_app}/com.qualcomm.location.apk ]];then
        blue "COS17 CN: HIDL GNSS vendor, using the base ROM com.qualcomm.location"
        cp -f build/portrom/images/${loc_app}/com.qualcomm.location.apk tmp/com.qualcomm.location.port.apk
        # The base app calls OnSubscriptionsChangedListener.getHandlerExecutor(),
        # gone in Android 17: NoSuchMethodError crash loop, same soft reboots.
        python3 bin/patch_qcom_location_subscription.py build/baserom/images/${loc_app}/com.qualcomm.location.apk \
            tmp/com.qualcomm.location.unaligned.apk || error "Failed to patch com.qualcomm.location for Android 17"
        otatools/bin/zipalign -f -p 4 tmp/com.qualcomm.location.unaligned.apk build/portrom/images/${loc_app}/com.qualcomm.location.apk
        rm -f tmp/com.qualcomm.location.unaligned.apk
        python3 bin/apk_copy_sigblock.py --replace tmp/com.qualcomm.location.port.apk build/portrom/images/${loc_app}/com.qualcomm.location.apk \
            || error "Failed to give com.qualcomm.location the port signing block"
        rm -rf build/portrom/images/${loc_app}/oat tmp/com.qualcomm.location.port.apk
        [[ -f build/baserom/images/${loc_xml} ]] && cp -f build/baserom/images/${loc_xml} build/portrom/images/${loc_xml}
    fi
    unset loc_app loc_xml pp

    # Debloat: China-only stores, payment, carrier, caller-ID, content and
    # voice-assistant apps. Exact directory names only (no wildcard matching),
    # and nothing the framework, Settings, launcher search or theme store needs.
    cn_debloat=(
        # del-app (user-removable preloads)
        BaiduInput_U_Product_Del SogouInput_U_Product_Del heytapbook FinShellWallet
        Gamecenter KeKeUserCenterMember OPPOStore OPCommunity OplusQuickGame
        SoftsimRedteaRoaming BrowserVideo
        # app
        ADS Instant InstantService CardService KeKePay TasWallet Pictorial OHome CarLink
        # priv-app
        KeKeMarket HeyTapSpeechAssist CTAutoRegist NumberRecognition KeKeUserCenter OCar
    )
    for cn_app in "${cn_debloat[@]}";do
        for cn_dir in build/portrom/images/{my_stock,my_product,my_heytap,my_bigball,product}/{del-app,app,priv-app}/${cn_app};do
            [[ -d $cn_dir ]] && { yellow "COS17 CN debloat: ${cn_dir#build/portrom/images/}"; rm -rf "$cn_dir"; }
        done
    done
    unset cn_debloat cn_app cn_dir

    # GMS: CN ships GmsCore + GSF, but com.android.vending is the
    # GooglePlayServicesUpdater stub (no launcher activity, so no Play Store).
    # Put in the global COS17 Phonesky plus GooglePartnerSetup / GoogleRestore.
    # The CN privapp-permissions-google-product.xml already allowlists all
    # three. The APKs are not in git (Phonesky is over GitHub's 100 MB limit):
    # drop them in devices/common/gms_cos17cn/<Name>/<Name>.apk, taken from a
    # global COS17 my_product/priv-app.
    gms_src=devices/common/gms_cos17cn
    if [[ -f ${gms_src}/Phonesky/Phonesky.apk ]];then
        blue "COS17 CN: adding Play Store (Phonesky), GooglePartnerSetup, GoogleRestore"
        rm -rf build/portrom/images/{my_product,product}/priv-app/GooglePlayServicesUpdater
        for gms_app in Phonesky GooglePartnerSetup GoogleRestore;do
            [[ -f ${gms_src}/${gms_app}/${gms_app}.apk ]] || continue
            rm -rf build/portrom/images/my_product/priv-app/${gms_app}
            mkdir -p build/portrom/images/my_product/priv-app/${gms_app}
            cp -f ${gms_src}/${gms_app}/${gms_app}.apk build/portrom/images/my_product/priv-app/${gms_app}/
        done
        unset gms_app
    else
        yellow "COS17 CN: ${gms_src}/Phonesky/Phonesky.apk missing, Play Store stays the CN updater stub"
    fi

    # Circle to Search: CN has none of it. Needs the Google app (global
    # GoogleVelvet_CTS, 331 MB, same gitignored folder), the
    # OplusAiConfigOverlayCircleToSearch static overlay (sets
    # config_defaultContextualSearchPackageName, else system_server never
    # starts contextual_search), the CONTEXTUAL_SEARCH features and the oplus
    # navbar-hidden gesture features. The CN allowlists already cover the
    # Google app's privileged permissions. Only the CircleToSearch overlay:
    # OplusAiConfigOverlayCommon points other AI features at Google services.
    if [[ -f ${gms_src}/GoogleVelvet_CTS/GoogleVelvet_CTS.apk ]] && [[ -d ${gms_src}/cts ]];then
        blue "COS17 CN: adding Circle to Search (Google app + contextual search overlay/features)"
        rm -rf build/portrom/images/my_product/priv-app/GoogleVelvet_CTS
        mkdir -p build/portrom/images/my_product/priv-app/GoogleVelvet_CTS build/portrom/images/product/overlay \
                 build/portrom/images/my_product/etc/permissions build/portrom/images/my_product/etc/extension
        cp -f ${gms_src}/GoogleVelvet_CTS/GoogleVelvet_CTS.apk build/portrom/images/my_product/priv-app/GoogleVelvet_CTS/
        cp -f ${gms_src}/cts/OplusAiConfigOverlayCircleToSearch.apk build/portrom/images/product/overlay/
        cp -f ${gms_src}/cts/feature_contextualsearch.xml ${gms_src}/cts/permission_contextualsearch.xml \
              build/portrom/images/my_product/etc/permissions/
        cp -f ${gms_src}/cts/feature_contextualsearch_navbarhidden*.xml build/portrom/images/my_product/etc/extension/
    else
        yellow "COS17 CN: ${gms_src}/GoogleVelvet_CTS or ${gms_src}/cts missing, no Circle to Search"
    fi

    # Core Google apps, as on global COS17 (taken from a global my_product,
    # same gitignored folder, under core/{app,priv-app}/<Name>/<Name>.apk):
    # Speech Services, Gemini, Dialer, Contacts, Messages, ASI + Private
    # Compute Services, Gboard, Calendar, Lens, Files, Location History.
    # Gmail/Photos/YouTube/Maps/Chrome stay out: super has ~1.7 GB free.
    # Only the APKs: the global oat/ is compiled against another framework.
    #   core/overlay: GmsConfigOverlayGSA (Google app as default assistant),
    #     GmsConfigOverlayASI_Features, GmsConfigOverlayComms (Google Dialer /
    #     Messages / Contacts as defaults; replaces OplusConfigOverlayComms,
    #     which only sets the default dialer and SMS app at the same priority).
    #   core/permissions: the Dialer's privapp allowlist (enforced); the CN
    #     google-product allowlist and default-permissions cover the rest.
    if [[ -d ${gms_src}/core ]];then
        blue "COS17 CN: adding the core Google apps"
        for gapp_dir in ${gms_src}/core/app/* ${gms_src}/core/priv-app/*;do
            gapp=$(basename ${gapp_dir}); gpart=$(basename $(dirname ${gapp_dir}))
            [[ -f ${gapp_dir}/${gapp}.apk ]] || continue
            rm -rf build/portrom/images/{my_product,my_stock,my_heytap,my_bigball,product}/{app,priv-app,del-app}/${gapp}
            mkdir -p build/portrom/images/my_product/${gpart}/${gapp}
            cp -f ${gapp_dir}/${gapp}.apk build/portrom/images/my_product/${gpart}/${gapp}/
            echo "  my_product/${gpart}/${gapp}"
        done
        mkdir -p build/portrom/images/product/overlay build/portrom/images/my_product/etc/permissions
        cp -f ${gms_src}/core/overlay/*.apk build/portrom/images/product/overlay/ 2>/dev/null
        [[ -f ${gms_src}/core/overlay/GmsConfigOverlayComms.apk ]] && \
            rm -f build/portrom/images/{product,my_product,system_ext}/overlay/OplusConfigOverlayComms.apk
        cp -f ${gms_src}/core/permissions/*.xml build/portrom/images/my_product/etc/permissions/ 2>/dev/null
        unset gapp_dir gapp gpart

        # Power key hold -> Gemini: with oplus.software.speech_assist_for_breeno
        # PhoneWindowManagerExtImpl sends it to Breeno (absent); without it,
        # to the Google assistant (needs the GSA overlay above and Speech
        # Services as the recognizer, or no voice interaction service binds).
        if [[ -f ${gms_src}/core/app/GoogleGemini/GoogleGemini.apk ]];then
            for feat_xml in $(grep -rl 'oplus.software.speech_assist_for_breeno' build/portrom/images/my_*/etc build/portrom/images/{odm,product,system_ext}/etc 2>/dev/null);do
                sed -i '/oplus.software.speech_assist_for_breeno/d' ${feat_xml}
                blue "Power key: dropped speech_assist_for_breeno from ${feat_xml#build/portrom/images/}"
            done
            unset feat_xml
        fi
    else
        yellow "COS17 CN: ${gms_src}/core missing, no Google Dialer, Gemini or other core Google apps"
    fi

    # Settings > Google > "Google Mobile Services" (System customize_control_cn_gms)
    # starts off on CN: SettingsProvider seeds it from
    # integer/oplus_customize_control_cn_gms_defalut = 0 on first boot.
    sp_apk=build/portrom/images/system_ext/priv-app/SettingsProvider/SettingsProvider.apk
    if [[ -f ${sp_apk} ]];then
        cp -f ${sp_apk} tmp/SettingsProvider.stock.apk
        if python3 bin/arsc_set_bool.py ${sp_apk} oplus_customize_control_cn_gms_defalut int:1;then
            python3 bin/apk_copy_sigblock.py tmp/SettingsProvider.stock.apk ${sp_apk} \
                || error "Failed to restore the SettingsProvider signing block"
            blue "COS17 CN: Google Mobile Services on by default"
        else
            cp -f tmp/SettingsProvider.stock.apk ${sp_apk}
        fi
        rm -f tmp/SettingsProvider.stock.apk
    fi
    unset gms_src sp_apk
fi

# -- BakaSU preload ---------------------------------------------------------------
# The root manager as a removable preload: del-app installs it to /data on
# first boot, so it updates like any app. Local only (gitignored):
# devices/common/prebuilt/BakaSU/BakaSU.apk.
if [[ -f devices/common/prebuilt/BakaSU/BakaSU.apk ]];then
    if [[ -d build/portrom/images/my_stock ]];then
        bakasu_dir=build/portrom/images/my_stock/del-app/BakaSU
    else
        bakasu_dir=build/portrom/images/product/app/BakaSU
    fi
    rm -rf ${bakasu_dir}; mkdir -p ${bakasu_dir}
    cp -f devices/common/prebuilt/BakaSU/BakaSU.apk ${bakasu_dir}/BakaSU.apk
    blue "BakaSU: preloaded in ${bakasu_dir#build/portrom/images/}"
    unset bakasu_dir
fi

# -- display_fix (bin/port_config): replacement LCD panels ---------------------
# Third-party LCDs report themselves as the stock AMOLED but only scan out at
# 60 Hz, so SurfaceFlinger at 120 Hz misses nearly every frame. A boot service
# locks 60 Hz, vivid colour and touch game mode via settings on every boot.
if [[ "${display_fix}" == "true" ]];then
    blue "display_fix: 60 Hz lock + vivid colour + touch game mode for replacement LCD panels"
    cp -f devices/common/display_fix/brina_display_fix.sh build/portrom/images/system/system/bin/brina_display_fix.sh
    cp -f devices/common/display_fix/brina_display_fix.rc build/portrom/images/system/system/etc/init/brina_display_fix.rc
    chmod 755 build/portrom/images/system/system/bin/brina_display_fix.sh
    df_fc="build/portrom/images/config/system_file_contexts"
    df_fs="build/portrom/images/config/system_fs_config"
    grep -q '^/system/system/bin/brina_display_fix\\.sh ' ${df_fc} || echo '/system/system/bin/brina_display_fix\.sh u:object_r:system_file:s0' >> ${df_fc}
    grep -q '^/system/system/etc/init/brina_display_fix\\.rc ' ${df_fc} || echo '/system/system/etc/init/brina_display_fix\.rc u:object_r:system_file:s0' >> ${df_fc}
    grep -q '^system/system/bin/brina_display_fix.sh ' ${df_fs} || echo 'system/system/bin/brina_display_fix.sh 0 2000 0755' >> ${df_fs}
    grep -q '^system/system/etc/init/brina_display_fix.rc ' ${df_fs} || echo 'system/system/etc/init/brina_display_fix.rc 0 0 0644' >> ${df_fs}
    # ADFR (adaptive refresh, AMOLED "fake frame" insertion) off for LCDs.
    df_prop=build/portrom/images/my_product/etc/bruce/build.prop
    if [[ -f ${df_prop} ]];then
        sed -i '/^persist.oplus.display.vrr.adfr=/d' ${df_prop}
        echo "persist.oplus.display.vrr.adfr=0" >> ${df_prop}
    fi
    unset df_prop
    green "display_fix applied"
fi

sparkle "💅  the glow-up"
blue "Optimising system... giving it a little glow-up"
cp devices/common/espresso.prop build/portrom/images/product/etc/
echo "import /product/etc/espresso.prop" >> build/portrom/images/system/system/build.prop

for zip in $(find devices/${base_product_device}/ -name "*.zip"); do
    if unzip -l $zip | grep -q "anykernel.sh" ;then
        blue "Custom Kernel zip $zip detected [Anykernel]"
        if echo $zip | grep -q ".*-KSU" ; then
          unzip $zip -d tmp/anykernel-ksu/ > /dev/null 2>&1
        elif echo $zip | grep -q ".*-NoKSU" ; then
          unzip $zip -d tmp/anykernel-noksu/ > /dev/null 2>&1
        else
          unzip $zip -d tmp/anykernel/ > /dev/null 2>&1
        fi
    fi
done
for anykernel_dir in tmp/anykernel*; do
    if [ -d "$anykernel_dir" ]; then
        blue "Start integrating custom kernel into boot.img"
        kernel_file=$(find "$anykernel_dir" -name "Image" -exec readlink -f {} +)
        dtb_file=$(find "$anykernel_dir" -name "dtb" -exec readlink -f {} +)
        dtbo_img=$(find "$anykernel_dir" -name "dtbo.img" -exec readlink -f {} +)
        if [[ "$anykernel_dir" == *"-ksu"* ]]; then
            [[ -f $dtbo_img ]] && cp $dtbo_img ${work_dir}/devices/$base_product_device/dtbo_ksu.img
            patch_kernel "$kernel_file" "$dtb_file" "boot_ksu.img"
            blue "New boot_ksu.img generated"
        elif [[ "$anykernel_dir" == *"-noksu"* ]]; then
            [[ -f $dtbo_img ]] && cp $dtbo_img ${work_dir}/devices/$base_product_device/dtbo_noksu.img
            patch_kernel "$kernel_file" "$dtb_file" "boot_noksu.img"
            blue "New boot_noksu.img generated"
        else
            [[ -f $dtbo_img ]] && cp $dtbo_img ${work_dir}/devices/$base_product_device/dtbo_custom.img
            patch_kernel "$kernel_file" "$dtb_file" "boot_custom.img"
            blue "New boot_custom.img generated"
        fi
    fi
    rm -rf $anykernel_dir
done


while IFS= read -r prop; do
    val=$(grep -E '^ro.build.kernel.id=' "$prop" | cut -d= -f2)
    if [ -n "$val" ]; then
        kernel_id="$val"
        kernel_prop="$prop"
        break
    fi
done < <(find "$work_dir/build/portrom/images" -type f -name "build.prop")

kernel_major=$(echo "$kernel_id" | grep -Eo '^[0-9]+\.[0-9]+')

kmi=""
case "$kernel_major" in
    6.1)  kmi="android14-6.1" ;;
    6.6)  kmi="android15-6.6" ;;
    6.12) kmi="android16-6.12" ;;
esac

if [ -z "$kmi" ]; then
    echo "⚠ No matching KMI found (ro.build.kernel.id=$kernel_id), skipping ksud patch for init_boot"
else
    echo "✔ Kernel version $kernel_major detected → using KMI: $kmi"
    mkdir -p tmp/init_boot
    cd tmp/init_boot
    cp -f ${work_dir}/build/baserom/images/init_boot.img ${work_dir}/tmp/init_boot
    ksud boot-patch \
        -b "${work_dir}/tmp/init_boot/init_boot.img" \
        --magiskboot magiskboot \
        --kmi "$kmi"
    mv -f ${work_dir}/tmp/init_boot/kernelsu_*.img ${work_dir}/build/baserom/images/init_boot-kernelsu.img
    cd $work_dir
fi

# Apply the remaining Android 16/17 post-data compatibility fixes. This stage
# is placed after device overlays and before fspatch/contextpatch/repack so
# all generated metadata sees the final file tree.
if ! _port::stage_postdata_compat; then
    error "Android 16/17 post-data fixes failed -- this one's a tearjerker"
    exit 1
fi

# Android 17 Qualcomm HIDL ports optionally use the common VNDK-30 IMS APK.
# The helper is gated by the extracted VINTF declarations and is a no-op when
# the asset is unavailable or the target already exposes AIDL IMS.
if ! _port::patch_ims_stack_for_vndk30; then
    error "IMS compatibility patch failed"
    exit 1
fi

# Platform-specific SELinux fixes. They are type-gated and no-op for unrelated
# devices; when a host secilc is available they also refresh the ODM
# precompiled policy blobs.
if ! _port::patch_performance_sepolicy; then
    error "Performance HAL SELinux fix failed"
    exit 1
fi
if ! _port::patch_display_panel_sepolicy; then
    error "Display panel SELinux fix failed"
    exit 1
fi
if ! _port::apply_op8pro_a17_fixes || ! _port::patch_op8pro_sepolicy; then
    error "OnePlus 8 Pro Android 17 fixes failed"
    exit 1
fi

# Add erofs filesystem fstab
# if [ ${pack_type} == "EROFS" ];then
#     yellow "Validating whether adding erofs mount points is needed."
#     if ! grep -q "erofs" build/portrom/images/vendor/etc/fstab.qcom ; then
#                for pname in system odm vendor product mi_ext system_ext; do
#                      sed -i "/\/${pname}[[:space:]]\+ext4/{p;s/ext4/erofs/;s/ro,barrier=1,discard/ro/;}" build/portrom/images/vendor/etc/fstab.qcom
#                      added_line=$(sed -n "/\/${pname}[[:space:]]\+erofs/p" build/portrom/images/vendor/etc/fstab.qcom)
#                     if [ -n "$added_line" ]; then
#                         yellow "Adding mount point $pname"
#                     else
#                         error "Adding failed, please check."
#                         exit 1
                        
#                     fi
#                 done
#     fi
# fi

# Disable avb verification
blue "Disable avb verification."
disable_avb_verify build/portrom/images/

# data encryption
remove_data_encrypt=$(grep "remove_data_encryption" bin/port_config |cut -d '=' -f 2)
if [[ ${remove_data_encrypt} == "true" ]];then
    DECRYPTRD="-DECRYPTED"
    blue "Disable data encryption"
    for fstab in $(find build/portrom/images -type f -name "fstab.*");do
        blue "Target: $fstab"
        sed -i "s/,fileencryption=aes-256-xts:aes-256-cts:v2+inlinecrypt_optimized+wrappedkey_v0//g" $fstab
        sed -i "s/,fileencryption=aes-256-xts:aes-256-cts:v2+emmc_optimized+wrappedkey_v0//g" $fstab
        sed -i "s/,fileencryption=aes-256-xts:aes-256-cts:v2//g" $fstab
        sed -i "s/,metadata_encryption=aes-256-xts:wrappedkey_v0//g" $fstab
        sed -i "s/,fileencryption=aes-256-xts:wrappedkey_v0//g" $fstab
        sed -i "s/,metadata_encryption=aes-256-xts//g" $fstab
        sed -i "s/,fileencryption=aes-256-xts//g" $fstab
        sed -i "s/,fileencryption=ice//g" $fstab
        sed -i "s/fileencryption/encryptable/g" $fstab
    done
fi

# for pname in ${port_partition};do
#     rm -rf build/portrom/images/${pname}.img
# done
echo "${pack_type}">fstype.txt
if [[ $super_extended == true ]];then
    superSize=$(bash bin/getSuperSize.sh "others")
elif [[ $base_product_model == "KB2000" ]] && [[ "$is_ab_device" == false ]] ; then
    # OnePlus 8T A-only ROM
    echo ro.product.cpuinfo=SM8250 >> build/portrom/images/my_manifest/build.prop
    superSize=$(bash bin/getSuperSize.sh OnePlus9R)
elif [[ $base_product_model == "LE2101" ]]; then
    # "9R IN"
    superSize=$(bash bin/getSuperSize.sh OnePlus8T)
else
    superSize=$(bash bin/getSuperSize.sh $base_product_device)
fi

# ── Camera glass UI — OnePlus 9 Pro / OnePlus 9 ─────────────────────────────
# The ColorOS 16 camera picks between its redesigned translucent ("glass") layout
# and the legacy opaque one from the ODM vendor tag
# com.oplus.camera.integration.ui.support, read through CameraUnit's FeatureApi.
# The 9-series ODM is the stock 2022 one and ships that tag as 0, so the camera
# silently falls back to the old UI.
#
# This runs LAST, immediately before the partitions are packed, because several
# earlier stages rewrite the odm tree wholesale — devices/<dev>/overlay, the
# odm_selinux_fix zip, and any module whose script.sh does
# `cp -rf $module_files/* build/portrom/images/`. Anything patched before them is
# silently reverted. Nothing touches the filesystem tree after this point, so this
# is the only position where the edit is guaranteed to reach the image.
#
# NOTE: only values of tags ALREADY in this file can be changed. Tag names that
# are absent are not registered in the HAL's vendor tag descriptor, so adding
# entries here does nothing — verified the hard way against zoom/none-SAT tags.
if [[ "${base_product_device}" == "OnePlus9Pro" ]] || [[ "${base_product_device}" == "OnePlus9" ]];then
    camera_vendor_config="build/portrom/images/odm/etc/camera/config/oplus_camera_config"
    if [[ ! -f "${camera_vendor_config}" ]];then
        # Some ODM builds move it; fall back to a search rather than silently skipping.
        camera_vendor_config=$(find build/portrom/images/odm -name oplus_camera_config -type f 2>/dev/null | head -n1)
    fi
    if [[ -n "${camera_vendor_config}" ]] && [[ -f "${camera_vendor_config}" ]];then
        if grep -q "com.oplus.camera.integration.ui.support" "${camera_vendor_config}";then
            sed -i '/com.oplus.camera.integration.ui.support/,+3 s/"Value": *"0"/"Value": "1"/' "${camera_vendor_config}"
            glass_ui_value=$(grep -A3 "com.oplus.camera.integration.ui.support" "${camera_vendor_config}" \
                | grep '"Value"' | head -n1 | cut -d'"' -f4)
            if [[ "${glass_ui_value}" == "1" ]];then
                blue "Camera: ColorOS 16 glass UI enabled (integration.ui.support=1) in ${camera_vendor_config}"
            else
                error "Camera: glass UI patch did not stick — integration.ui.support is still '${glass_ui_value}'"
            fi
            unset glass_ui_value
        else
            yellow "Camera: integration.ui.support absent from ${camera_vendor_config}, skipping glass UI patch"
        fi
        # Lumo colour palette (Tonality / Saturation / Soft light pad and the
        # styles): OplusCamera's CameraConfig reads
        # com.oplus.feature.color.palette.support straight from this file
        # (CommonUtil.isSupportPalette, the GL 3D LUT preview), so unlike the
        # HAL tags above, adding the entry works. The 9-series ODM has none.
        # The pad's Soft light has its own switch per mode, and the palette is
        # offered in Photo, Portrait and Night. Without the mode's tag the camera
        # always reads soft light as "default" and the control does nothing: the
        # 9 Pro ODM lacks the Portrait one, the OnePlus 9 ODM the other two.
        if python3 -I - "${camera_vendor_config}" <<'EOF'
import json, sys
p = sys.argv[1]
s = open(p, encoding='utf-8', newline='').read()
have = {e.get('VendorTag') for e in json.loads(s) if isinstance(e, dict)}
nl = '\r\n' if '\r\n' in s else '\n'
for tag in ('com.oplus.feature.color.palette.support',
            'com.ocs.camera.ipu.soft.light.support',             # Portrait
            'com.ocs.camera.ipu.soft.light.photo.mode.support',
            'com.ocs.camera.ipu.soft.light.night.mode.support'):
    if tag in have:
        continue
    end = s.rindex(']')
    body = s[:end].rstrip()
    s = body + (',' if body.endswith('}') else '') + nl + nl + '{' + nl + \
        '  "VendorTag": "' + tag + '",' + nl + \
        '  "Type": "Byte",' + nl + '  "Count": "1",' + nl + '  "Value": "1"' + nl + '}' + nl + s[end:]
json.loads(s)
open(p, 'w', encoding='utf-8', newline='').write(s)
EOF
        then
            blue "Camera: Lumo colour palette and its Soft light enabled"
        else
            error "Camera: could not add the colour palette tags"
        fi
    else
        yellow "Camera: odm vendor-tag config not found, skipping glass UI patch"
    fi
    unset camera_vendor_config
fi

# Front camera crash: if the main camera's OIS chip stops answering, camera.ko
# keeps their shared control bus locked until a reboot, and opening the front
# camera then aborts the camera service. Let the bus be set up again.
if [[ ${base_device_family} == "OPSM8350" ]];then
    mapfile -t camera_kos < <(find build/portrom/images/vendor/lib/modules -name camera.ko -type f 2>/dev/null)
    if [[ ${#camera_kos[@]} -gt 0 ]];then
        python3 bin/patch_camera_cci_recover.py "${camera_kos[@]}" \
            || yellow "Camera: control bus check not found in camera.ko, front camera may crash if OIS is faulty"
    fi
    unset camera_kos
fi

# Random camera crash on opening: libCombineLut.so frees pointers it never set
# when its colour tables are missing. See bin/patch_camera_combinelut.py.
mapfile -t camera_luts < <(find build/portrom/images/{my_product,product,system_ext}/ -path '*OplusCamera*' -name libCombineLut.so -type f 2>/dev/null)
if [[ ${#camera_luts[@]} -gt 0 ]];then
    python3 bin/patch_camera_combinelut.py "${camera_luts[@]}" \
        || yellow "Camera: libCombineLut.so has changed, random crash on opening not patched"
fi
unset camera_luts

# ── BrinaOS branding overlays ──────────────────────
# Static RROs compiled or copied out of devices/common/rro/ into product/overlay.
# Like the camera patch above they run last on purpose: any module whose script.sh
# does `cp -rf $module_files/* build/portrom/images/` can replace whole partition
# trees, so an overlay installed earlier can quietly disappear before packing.
#
# BrinaOSOtaCard swaps the picture behind the About device / OTA card on every port
# the toolkit builds, and repaints about_phone_name_version_color - the one colour
# Settings tints the device name and the version number with, a pale pink picked
# for the stock artwork - so the whole card reads white.
#
# To change the picture, replace the files in
# devices/common/rro/BrinaOSOtaCard/res/drawable/ - keep the resource names, the
# extension can be jpg/png/webp. Settings stretches them to fill the card rather
# than centre-cropping, so the aspect matters: the portrait names want roughly
# 984x840 and the *_land ones roughly 1550x840. There is no text shadow anywhere
# on that card, so a bright photo needs a scrim baked in or the labels vanish;
# devices/common/rro/tools/ has the crop-and-scrim tool that made the ones in tree.
#
# The whole branding section below is gated on --Brina: a plain port gets none of
# these overlays. (Body kept at its existing indent to keep the diff readable.)
if [[ $brina_mode == true ]]; then
build_static_rro BrinaOSOtaCard

# ColorOS 17 redraws the About card: the OS name is a bitmap (brand_logo,
# 663x183, lavender fill and soft glow) rather than COS16's white vectors, so
# BrinaOSBrandName looks out of place there. BrinaOSBrandName17 is the same
# card restyled for 17 - the BrinaOS wordmark at the stock glyph size, fill and
# glow (tools/Logo17.java) - and applies on CN and global alike.
if [[ "${port_oplusrom_version%%.*}" == "17" ]];then
    build_static_rro BrinaOSBrandName17

    # The COS17 card plays the stock live-wallpaper video and only falls back to
    # its drawables (about_device_top_video_*_17, which BrinaOSOtaCard replaces
    # with the BrinaOS art, made by tools/Card17.java) when there is none.
    # Point the card at video names that do not exist; the wallpaper is untouched.
    settings_apk=build/portrom/images/system_ext/priv-app/Settings/Settings.apk
    if [[ -f ${settings_apk} ]];then
        cp -f ${settings_apk} tmp/Settings.card.stock.apk
        if python3 bin/patch_settings_card_video.py tmp/Settings.card.stock.apk tmp/Settings.card.unaligned.apk;then
            otatools/bin/zipalign -f -p 4 tmp/Settings.card.unaligned.apk ${settings_apk} \
                && python3 bin/apk_copy_sigblock.py tmp/Settings.card.stock.apk ${settings_apk} \
                || error "Failed to rebuild Settings for the About card"
            rm -rf $(dirname ${settings_apk})/oat
            blue "About card: BrinaOS artwork instead of the wallpaper video"
        else
            yellow "About card: video lookup not found; the card keeps the wallpaper video"
            cp -f tmp/Settings.card.stock.apk ${settings_apk}
        fi
        rm -f tmp/Settings.card.stock.apk tmp/Settings.card.unaligned.apk
    fi
    unset settings_apk
fi

if [[ $portIsColorOSGlobal == true ]];then
    # BrinaOSBrandName renames the OS on the About device page. There is no
    # "ColorOS" string anywhere in Settings - the name is drawn as a logotype - so
    # this overrides the four vectors that carry it: brand_logo on the older
    # layout, brand_logo_16_1 on 16.1, about_device_easter_egg_logo behind the
    # long-press easter egg, and coloros_15. The BrinaOS wordmark is drawn in the
    # ColorOS letterforms themselves rather than a lookalike font; the tools
    # README explains how. (COS17 uses BrinaOSBrandName17 above instead.)
    [[ "${port_oplusrom_version%%.*}" == "17" ]] || build_static_rro BrinaOSBrandName

    # BrinaOSUpdateApp does the same job for the Software update app, which draws
    # its own card: kv_bg_16* is the picture behind it, logo_coloros* is the
    # small wordmark, and kv_16 / kv_16_1 are the giant version numerals the card
    # shows at "Version up to date" - stock draws those in the ColorOS gradient,
    # which is why that screen kept reading ColorOS until they were overridden.
    # The app keeps all of these as bitmaps; mkkv.sh recolours the numerals to
    # BrinaOS gold and the tools README covers regenerating the rest.
    build_static_rro BrinaOSUpdateApp

    # BrinaOSAiName renames OPPO AI to BrinaAI. The Settings row and the page it
    # opens both belong to com.oplus.pantanal.ums rather than to Settings, which
    # has no "OPPO AI" string at all, so the overlay targets UMS.
    [[ "${port_oplusrom_version%%.*}" == "17" ]] || build_static_rro BrinaOSAiName

    # BrinaOSSetupWizard rebrands com.coloros.bootreg - the setup flow that runs
    # on first boot and after a wipe. Its last page animates the word "ColorOS"
    # on before the Get started button, as a Lottie rather than as text, so the
    # overlay ships a replacement composition with the BrinaOS wordmark in it;
    # the welcome page's background becomes the Sabrina theme. res/values/colors
    # recolours bootreg's own COUI primaries (coui_color_primary_blue/_green and
    # color_blue/_green) to BrinaOS gold, so every Next/Get started button,
    # progress dot, activated control and link across the whole flow - not just
    # the hero screens - reads gold. Both blue and green primaries are overridden
    # because ColorOS picks the accent from the system theme, which can be either.
    # None of this shows up again until the next wipe, so testing means factory
    # resetting.
    [[ "${port_oplusrom_version%%.*}" == "17" ]] || build_static_rro BrinaOSSetupWizard
fi

# COS17, CN and global alike: the UMS strings (OPPO AI -> BrinaAI, tagline "Your
# Short n' Sweet AI") and the bootreg resources are unchanged from 16, so the
# same overlays apply. On 17 the last setup page plays a mascot video
# (raw/anim_of_complete_page, no text in it) above the same complete_page_logo
# Lottie the overlay replaces.
if [[ "${port_oplusrom_version%%.*}" == "17" ]];then
    build_static_rro BrinaOSAiName
    build_static_rro BrinaOSSetupWizard
fi
fi  # brina_mode -- end of BrinaOS branding overlays

# The dual-row signal status bar with the big 5G glyph is a functional SystemUI
# improvement rather than BrinaOS branding, so it ships on every ColorOS-global
# port regardless of --Brina. Four static RROs against SystemUI and nothing else,
# so the Magisk module they came out of is not needed - see the README beside them
# for what else that module shipped and why none of it was carried over.
#
# PuiThemeStatusIcon.apk in there is patched rather than shipped as the author
# built it: its dual-row bars fill their canvas, and SystemUI stacks the bars and
# the data-type glyph in one end-aligned FrameLayout, so every G/E/3G/4G/5G glyph
# landed on top of the bars. devices/common/rro/tools/mkfix.py is what patched it
# and what to re-run after dropping in a newer module.
if [[ $portIsColorOSGlobal == true ]]; then
    install_prebuilt_rro DualRowStatusBar
fi


sparkle "🎀  packing it all up"
green "Super image size: ${superSize}"
green "Packing img -- short n' sweet"
for pname in ${super_list};do
    if [ -d "build/portrom/images/$pname" ];then
        if [[ "$OSTYPE" == "darwin"* ]];then
            thisSize=$(find build/portrom/images/${pname} | xargs stat -f%z | awk ' {s+=$1} END { print s }' )
        else
            thisSize=$(du -sb build/portrom/images/${pname} |tr -cd 0-9)
        fi
        blue "Packing [${pname}.img] with [$pack_type] filesystem"
        python3 bin/fspatch.py build/portrom/images/${pname} build/portrom/images/config/${pname}_fs_config
        python3 bin/contextpatch.py build/portrom/images/${pname} build/portrom/images/config/${pname}_file_contexts
        # contextpatch.py rebuilds vendor_file_contexts from the extracted
        # tree and drops recursive rules that do not correspond to a concrete
        # file.  Re-apply the Android 17 overlay and /dev/ion rules before
        # mkfs.erofs consumes the final file-contexts file.
        if [[ ${port_android_version} == 17 && ${pname} == "vendor" ]];then
            if ! a17_patch_vendor_context_file \
                "build/portrom/images/config/vendor_file_contexts" \
                "build/diagnostics/a17-compat/originals/vendor-file-contexts";then
                error "Final vendor_file_contexts validation failed before repack"
                exit 1
            fi
        fi
        #perl -pi -e 's/\\@/@/g' build/portrom/images/config/${pname}_file_contexts
        # Check the exit status: a failed mkfs.erofs leaves a truncated image behind.
        if mkfs.erofs -zlz4hc,9 --mount-point ${pname} --fs-config-file build/portrom/images/config/${pname}_fs_config --file-contexts build/portrom/images/config/${pname}_file_contexts -T 1648635685 build/portrom/images/${pname}.img build/portrom/images/${pname} && \
           [ -f "build/portrom/images/${pname}.img" ];then
            green "Packing [${pname}.img] successfully with [erofs] format"
            #rm -rf build/portrom/images/${pname}
        else
            error "Failed to pack [${pname}]"
            exit 1
        fi
        unset fsType
        unset thisSize
    fi
done


rm fstype.txt

if [[ ${port_vendor_brand} == "realme" ]];then
    os_type="RealmeUI"
else
    os_type="ColorOS"
fi
rom_version=$(cat build/portrom/images/my_manifest/build.prop | grep "ro.build.display.id=" |  awk 'NR==1' | cut -d "=" -f2 | cut -d "(" -f1)
for img in $(find build/baserom/ -type f -name "vbmeta*.img");do
    blue "Disable vbmeta verify: $img"
    python3 bin/patch-vbmeta.py ${img} > /dev/null 2>&1
done
if [[ -f devices/${base_product_device}/recovery.img ]]; then
  cp -rfv devices/${base_product_device}/recovery.img build/baserom/images/
fi

if [[ -f devices/${base_product_device}/vendor_boot.img ]]; then
  cp -rfv devices/${base_product_device}/vendor_boot.img build/baserom/images/
fi

if [[ -f devices/${base_product_device}/abl.img ]]; then
  cp -rfv devices/${base_product_device}/abl.img build/portrom/images/
fi

if [[ -f devices/${base_product_device}/odm.img ]]; then
  cp -rfv devices/${base_product_device}/odm.img build/portrom/images/
fi

if [[ -f devices/${base_product_device}/tz.img ]]; then
  cp -rfv devices/${base_product_device}/tz.img build/baserom/images/
fi

if [[ -f devices/${base_product_device}/keymaster.img ]]; then
  cp -rfv devices/${base_product_device}/keymaster.img build/baserom/images/
fi

if [[ $is_ab_device == true ]]; then
    if [[ ! -f build/portrom/images/my_preload.img ]];then
        cp -rfv devices/common/my_preload_empty.img build/portrom/images/my_preload.img
    fi
    if [[ ! -f build/portrom/images/my_company.img ]];then
        cp -rfv devices/common/my_company_empty.img build/portrom/images/my_company.img
    fi
elif [[ $is_ab_device == false ]];then
    rm -rf build/portrom/images/my_company.img
    rm -rf build/portrom/images/my_preload.img
fi

pack_timestamp=$(date +"%m%d%H%M")
if [[ $pack_method == "stock" ]];then
    rm -rf out/target/product/${base_product_device}/
    mkdir -p out/target/product/${base_product_device}/IMAGES
    mkdir -p out/target/product/${base_product_device}/META
    for part in SYSTEM SYSTEM_EXT PRODUCT VENDOR ODM; do
        mkdir -p out/target/product/${base_product_device}/$part
    done
    mv -fv build/portrom/images/*.img out/target/product/${base_product_device}/IMAGES/
    if [[ -d build/baserom/firmware-update ]];then
        bootimg=$(find build/baserom/ -name "boot.img")
        cp -rf $bootimg out/target/product/${base_product_device}/IMAGES/
    else
        if [[ -f build/baserom/images/init_boot-kernelsu.img ]];then
            mv build/baserom/images/init_boot-kernelsu.img build/baserom/images/init_boot.img
        fi
        mv -fv build/baserom/images/*.img out/target/product/${base_product_device}/IMAGES/
    fi

    if [[ -d "devices/${base_product_device}" ]];then

        ksu_bootimg_file=$(find "devices/${base_product_device}/" -type f \( -name "*boot_ksu.img" -o -name "*boot_custom.img" -o -name "*boot_noksu.img" \) | head -n 1)
        dtbo_file=$(find "devices/${base_product_device}/" -type f \( -name "*dtbo_ksu.img" -o -name "*dtbo_custom.img" -o -name "*dtbo_noksu.img" \) | head -n 1)
        vendor_boot_file=$(find "devices/${base_product_device}/" -type f -name "vendor_boot.img" | head -n 1)

        if [ -n "$ksu_bootimg_file" ];then
            mv -fv "$ksu_bootimg_file" "out/target/product/${base_product_device}/IMAGES/boot.img"
        else
            spoof_bootimg "out/target/product/${base_product_device}/IMAGES/boot.img"
        fi

        if [ -n "$dtbo_file" ];then
            mv -fv "$dtbo_file" "out/target/product/${base_product_device}/IMAGES/dtbo.img"
        fi

        if [ -n "$vendor_boot_file" ];then
             cp -fv "$vendor_boot_file" "out/target/product/${base_product_device}/IMAGES/vendor_boot.img"
        fi
    fi
    # Applied to the staged image, after every other vendor_boot step, so this
    # is guaranteed to be what actually ships. patch_bootarg.py rewrites only
    # the 2048-byte cmdline field in the header - the vendor ramdisk and the dtb
    # are left byte-identical, so the first-stage modules cannot be disturbed.
    if [[ "$PORT_SELINUX_PERMISSIVE" == "true" ]] && [[ -f "out/target/product/${base_product_device}/IMAGES/vendor_boot.img" ]];then
        blue "Setting androidboot.selinux=permissive on vendor_boot"
        python3 bin/patch_bootarg.py "out/target/product/${base_product_device}/IMAGES/vendor_boot.img" androidboot.selinux=permissive || error "Failed to patch vendor_boot cmdline"
    fi

    rm -rf out/target/product/${base_product_device}/META/ab_partitions.txt
    rm -rf out/target/product/${base_product_device}/META/update_engine_config.txt
    rm -rf out/target/product/${base_product_device}/target-file.zip
    for part in out/target/product/${base_product_device}/IMAGES/*.img; do
        partname=$(basename "$part" .img)
        echo $partname >> out/target/product/${base_product_device}/META/ab_partitions.txt
        if echo $super_list | grep -q -w "$partname"; then
            super_list_info+="$partname "
            otatools/bin/map_file_generator $part ${part%.*}.map
        fi
    done 
    rm -rf out/target/product/${base_product_device}/META/dynamic_partitions_info.txt
    let groupSize=superSize-1048576
    {
        echo "super_partition_size=$superSize"
        echo "super_partition_groups=qti_dynamic_partitions"
        echo "super_qti_dynamic_partitions_group_size=$groupSize"
        echo "super_qti_dynamic_partitions_partition_list=$super_list_info"
        echo "virtual_ab=true"
        echo "virtual_ab_compression=true"
    } >> out/target/product/${base_product_device}/META/dynamic_partitions_info.txt

    {
        echo "default_system_dev_certificate=key/testkey"
        echo "recovery_api_version=3"
        echo "fstab_version=2"
        echo "ab_update=true"
     } >> out/target/product/${base_product_device}/META/misc_info.txt
    
    {
        echo "PAYLOAD_MAJOR_VERSION=2"
        echo "PAYLOAD_MINOR_VERSION=8"
    } >> out/target/product/${base_product_device}/META/update_engine_config.txt

    if [[ "$is_ab_device" == false ]];then
        sed -i "/ab_update=true/d" out/target/product/${base_product_device}/META/misc_info.txt
        {
            echo "blockimgdiff_versions=3,4"
            echo "use_dynamic_partitions=true"
            echo "dynamic_partition_list=$super_list_info"
            echo "super_partition_groups=qti_dynamic_partitions"
            echo "super_qti_dynamic_partitions_group_size=$superSize"
            echo "super_qti_dynamic_partitions_partition_list=$super_list_info"
            echo "board_uses_vendorimage=true"
            echo "cache_size=402653184"

        } >> out/target/product/${base_product_device}/META/misc_info.txt
        mkdir -p out/target/product/${base_product_device}/OTA/bin
        for part in MY_PRODUCT MY_BIGBALL MY_CARRIER MY_ENGINEERING MY_HEYTAP MY_MANIFEST MY_REGION MY_STOCK;do
            mkdir -p out/target/product/${base_product_device}/$part
        done

        if [[ -f devices/${base_product_device}/OTA/bin/updater ]];then
            cp -rf devices/${base_product_device}/OTA/bin/updater out/target/product/${base_product_device}/OTA/bin
        else
            cp -rf devices/common/non-ab/OTA/updater out/target/product/${base_product_device}/OTA/bin
        fi
        if [[ -d build/baserom/firmware-update ]];then
            cp -rf build/baserom/firmware-update out/target/product/${base_product_device}/
        elif find build/baserom/ -type f \( -name "*.elf" -o -name "*.mdn" -o -name "*.bin" \) | grep -q .; then
            mkdir -p out/target/product/${base_product_device}/firmware-update
            for firmware in $(find build/baserom/ -type f \( -name "*.elf" -o -name "*.mdn" -o -name "*.bin" \));do
                mv -fv "$firmware" out/target/product/${base_product_device}/firmware-update
            done
            bootimg=$(find build/baserom/ -name "boot.img")
            dtboimg=$(find build/baserom/images -name "dtbo.img")
            vbmetaimg=$(find build/baserom/ -name "vbmeta.img")
            vbmeta_systemimg=$(find build/baserom/ -name "vbmeta_system.img")
            cp -rf $bootimg out/target/product/${base_product_device}/IMAGES/
            cp -rf $dtboimg out/target/product/${base_product_device}/firmware-update
            cp -rf $vbmetaimg out/target/product/${base_product_device}/firmware-update
            cp -rf $vbmeta_systemimg out/target/product/${base_product_device}/firmware-update
        fi

        if [[ -d build/baserom/storage-fw ]];then
            cp -rf build/baserom/storage-fw out/target/product/${base_product_device}/
            cp -rf build/baserom/ffu_tool out/target/product/${base_product_device}/storage-fw
        else
            cp -rf build/baserom/ffu_tool out/target/product/${base_product_device}/
    fi

        export OUT=$(pwd)/out/target/product/${base_product_device}/
        if [[ -f devices/${base_product_device}/releasetools.py ]];then
            cp -rf devices/${base_product_device}/releasetools.py out/target/product/${base_product_device}/META/
        else
            cp -rf devices/common/releasetools.py out/target/product/${base_product_device}/META/
        fi

        mkdir -p out/target/product/${base_product_device}/RECOVERY/RAMDISK/etc/
        if [[ -f devices/${base_product_device}/recovery.fstab ]];then
            cp -rf devices/${base_product_device}/recovery.fstab out/target/product/${base_product_device}/RECOVERY/RAMDISK/etc/
        else
            cp -rf devices/common/recovery.fstab out/target/product/${base_product_device}/RECOVERY/RAMDISK/etc/
        fi
    fi
    declare -A prop_paths=(
    ["system"]="SYSTEM"
    ["product"]="PRODUCT"
    ["system_ext"]="SYSTEM_EXT"
    ["vendor"]="VENDOR"
    ["my_manifest"]="ODM"
    
    )

    for dir in "${!prop_paths[@]}"; do
        prop_file=$(find "build/portrom/images/$dir" -type f -name "build.prop" -not -path "*/system_dlkm/*" -not -path "*/odm_dlkm/*" -print -quit)
        if [ -n "$prop_file" ]; then
            cp "$prop_file" "out/target/product/${base_product_device}/${prop_paths[$dir]}/"
        fi
    done
    target_folder=${rom_version#*_}
    pushd otatools
    export PATH=$(pwd)/bin/:$PATH
    mkdir -p ${work_dir}/out/$target_folder
    # delta_generator compresses one chunk per thread and runs many partitions at
    # once; with $(nproc) threads on a small-RAM box (e.g. WSL) it gets OOM-killed.
    # Budget ~1 GiB of RAM+swap per thread. Override with OTA_THREADS=<n>.
    if [[ -z "$OTA_THREADS" ]]; then
        mem_kb=$(awk '/MemAvailable|SwapFree/ {s+=$2} END {print s}' /proc/meminfo 2>/dev/null)
        OTA_THREADS=$(( ${mem_kb:-0} / 1048576 ))
        (( OTA_THREADS < 2 )) && OTA_THREADS=2
        (( OTA_THREADS > $(nproc) )) && OTA_THREADS=$(nproc)
    fi
    blue "Generating OTA payload with $OTA_THREADS thread(s)"
    if ! ./bin/ota_from_target_files --max_threads=$OTA_THREADS --enable_zucchini=false --enable_lz4diff=false ${work_dir}/out/target/product/${base_product_device}/ ${work_dir}/out/${base_product_device}-ota_full-${port_rom_version}-user-${port_android_version}.0.zip; then
        popd
        error "ota_from_target_files failed (exit -9 = out of memory: retry with OTA_THREADS=2 or give WSL more memory)"
        exit 1
    fi
    popd
    ziphash=$(md5sum out/${base_product_device}-ota_full-${port_rom_version}-user-${port_android_version}.0.zip |head -c 10)
    mv -f out/${base_product_device}-ota_full-${port_rom_version}-user-${port_android_version}.0.zip out/$target_folder/ota_full-${rom_version}-${port_product_model}-${pack_timestamp}-$regionmark-${portrom_version_security_patch}-${ziphash}.zip
    blue "Packing complete: out/$target_folder/ota_full-${rom_version}-${port_product_model}-${pack_timestamp}-$regionmark-${portrom_version_security_patch}-${ziphash}.zip"
else
   if [[ $is_ab_device == true ]]; then
        # Pack super.img
        blue "Packing super.img for V-AB device"
        lpargs="-F --virtual-ab --output build/portrom/images/super.img --metadata-size 65536 --super-name super --metadata-slots 3 --device super:$superSize --group=qti_dynamic_partitions_a:$superSize --group=qti_dynamic_partitions_b:$superSize"

        for pname in ${super_list};do
            if [ -f "build/portrom/images/${pname}.img" ];then
                subsize=$(du -sb build/portrom/images/${pname}.img |tr -cd 0-9)
                green "Super sub-partition [$pname] size: [$subsize]"
                args="--partition ${pname}_a:none:${subsize}:qti_dynamic_partitions_a --image ${pname}_a=build/portrom/images/${pname}.img --partition ${pname}_b:none:0:qti_dynamic_partitions_b"
                lpargs="$lpargs $args"
                unset subsize
                unset args
            fi
        done
    else
        blue "Packing super.img for A-only device"
        lpargs="-F --output build/portrom/images/super.img --metadata-size 65536 --super-name super --metadata-slots 2 --block-size 4096 --device super:$superSize --group=qti_dynamic_partitions:$superSize"
        for pname in ${super_list};do
            if [ -f "build/portrom/images/${pname}.img" ];then
                if [[ "$OSTYPE" == "darwin"* ]];then
                subsize=$(find build/portrom/images/${pname}.img | xargs stat -f%z | awk ' {s+=$1} END { print s }')
                else
                    subsize=$(du -sb build/portrom/images/${pname}.img |tr -cd 0-9)
                fi
                green "Super sub-partition [$pname] size: [$subsize]"
                args="--partition ${pname}:none:${subsize}:qti_dynamic_partitions --image ${pname}=build/portrom/images/${pname}.img"
                lpargs="$lpargs $args"
                unset subsize
                unset args
            fi
        done
    fi
    lpmake $lpargs
    if [ -f "build/portrom/images/super.img" ];then
        green "Packing super.img done."
    else
        error "Unable to pack super.img."
        exit 1
    fi
    #for pname in ${super_list};do
    #    rm -rf build/portrom/images/${pname}.img
    #done


    blue "Compressing super.img"
    zstd build/portrom/images/super.img -o build/portrom/super.zst

    blue "Generating flashing script"

    mkdir -p out/${os_type}_${rom_version}/META-INF/com/google/android/   
    mkdir -p out/${os_type}_${rom_version}/firmware-update
    mkdir -p out/${os_type}_${rom_version}/bin/windows/
    cp -rf bin/flash/platform-tools-windows/* out/${os_type}_${rom_version}/bin/windows/
    cp -rf bin/flash/windows_flash_script.bat out/${os_type}_${rom_version}/
    cp -rf bin/flash/mac_linux_flash_script.sh out/${os_type}_${rom_version}/
    cp -rf bin/flash/zstd out/${os_type}_${rom_version}/META-INF/
    mv -f build/portrom/*.zst out/${os_type}_${rom_version}/
    if [[ -f devices/${base_product_device}/update-binary ]];then
        cp -rf devices/${base_product_device}/update-binary out/${os_type}_${rom_version}/META-INF/com/google/android/
    else
        cp -rf bin/flash/update-binary out/${os_type}_${rom_version}/META-INF/com/google/android/
    fi
    if [[ $is_ab_device = "false" ]];then
        mv -f build/baserom/firmware-update/*.img out/${os_type}_${rom_version}/firmware-update
        for fwimg in $(ls out/${os_type}_${rom_version}/firmware-update |cut -d "." -f 1 |grep -vE "super|cust|preloader");do
            if [[ $fwimg == *"xbl"* ]] || [[ $fwimg == *"dtbo"* ]] ;then
                # Warning: If wrong xbl img has been flashed, it will cause phone hard brick, so we just skip it with fastboot mode.
                continue

            elif [[ ${fwimg} == "BTFM" ]];then
                part="bluetooth"
            elif [[ ${fwimg} == "cdt_engineering" ]];then
                part="engineering_cdt"
            elif [[ ${fwimg} == "dspso" ]];then
                part="dsp"
            elif [[ ${fwimg} == "keymaster64" ]];then
                part="keymaster"
            elif [[ ${fwimg} == "qupv3fw" ]];then
                part="qupfw"
            elif [[ ${fwimg} == "static_nvbk" ]];then
                part="static_nvbk"
            else
                part=${fwimg}                
            fi

            sed -i "/REM firmware/a \\\bin\\\windows\\\fastboot.exe flash "${part}" firmware-update\/"${fwimg}".img || exit /B 1" out/${os_type}_${rom_version}/windows_flash_script.bat
            sed -i "/# firmware/a fastboot flash "${part}" firmware-update\/"${fwimg}".img || exit 1" out/${os_type}_${rom_version}/mac_linux_flash_script.sh
        done
        sed -i "/_b/d" out/${os_type}_${rom_version}/META-INF/com/google/android/update-binary
        sed -i "s/_a//g" out/${os_type}_${rom_version}/META-INF/com/google/android/update-binary
        sed -i "/_b/d" out/${os_type}_${rom_version}/mac_linux_flash_script.sh
        sed -i "s/_a//g" out/${os_type}_${rom_version}/mac_linux_flash_script.sh
        sed -i '/^REM SET_ACTION_SLOT_A_BEGIN/,/^REM SET_ACTION_SLOT_A_END/d' out/${os_type}_${rom_version}/windows_flash_script.bat
        sed -i '/# SET_ACTION_SLOT_A_BEGIN/,/# SET_ACTION_SLOT_A_END/d' out/${os_type}_${rom_version}/mac_linux_flash_script.sh
    else
        mv -f build/baserom/images/*.img out/${os_type}_${rom_version}/firmware-update
        for fwimg in $(ls out/${os_type}_${rom_version}/firmware-update |cut -d "." -f 1 |grep -vE "super|cust|preloader");do
            if [[ $fwimg == *"xbl"* ]] || [[ $fwimg == *"dtbo"* ]] || [[ $fwimg == *"reserve"* ]] || [[ $fwimg == *"boot"* ]];then
                rm -rfv out/${os_type}_${rom_version}/firmware-update/*reserve*
                # Warning: If wrong xbl img has been flashed, it will cause phone hard brick, so we just skip it with fastboot mode.
                continue
            elif [[ $fwimg == "mdm_oem_stanvbk" ]] || [[ $fwimg == "spunvm" ]] ;then
                sed -i "/REM firmware/a \\\bin\\\windows\\\fastboot.exe flash "${fwimg}" firmware-update\/"${fwimg}".img || exit /B 1" out/${os_type}_${rom_version}/windows_flash_script.bat
                sed -i "/\# firmware/a fastboot flash "${fwimg}" firmware-update\/"${fwimg}".img || exit 1" out/${os_type}_${rom_version}/mac_linux_flash_script.sh
            elif [ "$(echo ${fwimg} |grep vbmeta)" != "" ];then
                sed -i "/REM firmware/a \\\bin\\\windows\\\fastboot.exe --disable-verity --disable-verification flash "${fwimg}"_b firmware-update\/"${fwimg}".img || exit /B 1" out/${os_type}_${rom_version}/windows_flash_script.bat
                sed -i "/REM firmware/a \\\bin\\\windows\\\fastboot.exe --disable-verity --disable-verification flash "${fwimg}"_a firmware-update\/"${fwimg}".img || exit /B 1" out/${os_type}_${rom_version}/windows_flash_script.bat
                sed -i "/\# firmware/a fastboot --disable-verity --disable-verification flash "${fwimg}"_b firmware-update\/"${fwimg}".img || exit 1" out/${os_type}_${rom_version}/mac_linux_flash_script.sh
                sed -i "/\# firmware/a fastboot --disable-verity --disable-verification flash "${fwimg}"_a firmware-update\/"${fwimg}".img || exit 1" out/${os_type}_${rom_version}/mac_linux_flash_script.sh
            else
                sed -i "/REM firmware/a \\\bin\\\windows\\\fastboot.exe flash "${fwimg}"_b firmware-update\/"${fwimg}".img || exit /B 1" out/${os_type}_${rom_version}/windows_flash_script.bat
                sed -i "/REM firmware/a \\\bin\\\windows\\\fastboot.exe flash "${fwimg}"_a firmware-update\/"${fwimg}".img || exit /B 1" out/${os_type}_${rom_version}/windows_flash_script.bat
                sed -i "/\# firmware/a fastboot flash "${fwimg}"_b firmware-update\/"${fwimg}".img || exit 1" out/${os_type}_${rom_version}/mac_linux_flash_script.sh
                sed -i "/\# firmware/a fastboot flash "${fwimg}"_a firmware-update\/"${fwimg}".img || exit 1" out/${os_type}_${rom_version}/mac_linux_flash_script.sh
            fi
        done
    fi

    sed -i "s/device_code/${base_product_device}/g" out/${os_type}_${rom_version}/windows_flash_script.bat
    sed -i "s/REGIONMARK/${regionmark}/g" out/${os_type}_${rom_version}/windows_flash_script.bat
    sed -i "s/device_code/${base_product_device}/g" out/${os_type}_${rom_version}/mac_linux_flash_script.sh
    sed -i "s/REGIONMARK/${regionmark}/g" out/${os_type}_${rom_version}/mac_linux_flash_script.sh
    sed -i "s/device_code/${base_product_device}/g" out/${os_type}_${rom_version}/META-INF/com/google/android/update-binary
    sed -i "s/REGIONMARK/${regionmark}/g" out/${os_type}_${rom_version}/META-INF/com/google/android/update-binary
    sed -i "s/portversion/${port_rom_version}/g" out/${os_type}_${rom_version}/META-INF/com/google/android/update-binary
    sed -i "s/baseversion/${base_rom_version}/g" out/${os_type}_${rom_version}/META-INF/com/google/android/update-binary
    sed -i "s/andVersion/${port_android_version}/g" out/${os_type}_${rom_version}/META-INF/com/google/android/update-binary
    sed -i "s/PROJECT_CODE/${base_device_code}/g" out/${os_type}_${rom_version}/META-INF/com/google/android/update-binary

    unix2dos out/${os_type}_${rom_version}/windows_flash_script.bat

    # disable vbmeta
    for img in $(find out/${os_type}_${rom_version}/ -type f -name "vbmeta*.img");do
        blue "Disable vbmeta verify: $img"
        python3 bin/patch-vbmeta.py ${img}
    done

    ksu_bootimg_file=$(find devices/$base_product_device/ -type f -name "*boot_ksu.img")
    nonksu_bootimg_file=$(find devices/$base_product_device/ -type f -name "*boot_noksu.img")
    custom_bootimg_file=$(find devices/$base_product_device/ -type f -name "*boot_custom.img")

    if [[ -f $nonksu_bootimg_file ]];then
        nonksubootimg=$(basename "$nonksu_bootimg_file")
        mv -f $nonksu_bootimg_file out/${os_type}_${rom_version}/
        mv -f  devices/$base_product_device/dtbo_noksu.img out/${os_type}_${rom_version}/firmware-update/dtbo_noksu.img
        sed -i "s/boot_official.img/$nonksubootimg/g" out/${os_type}_${rom_version}/META-INF/com/google/android/update-binary
        sed -i "s/boot_official.img/$nonksubootimg/g" out/${os_type}_${rom_version}/windows_flash_script.bat
        sed -i "s/boot_official.img/$nonksubootimg/g" out/${os_type}_${rom_version}/mac_linux_flash_script.sh
        sed -i "s/dtbo.img/dtbo_noksu.img/g" out/${os_type}_${rom_version}/META-INF/com/google/android/update-binary
        sed -i "s/dtbo.img/dtbo_noksu.img/g" out/${os_type}_${rom_version}/windows_flash_script.bat
        sed -i "s/dtbo.img/dtbo_noksu.img/g" out/${os_type}_${rom_version}/mac_linux_flash_script.sh
        sed -i '/^REM OFFICAL_BOOT_START/,/^REM OFFICAL_BOOT_END/d' out/${os_type}_${rom_version}/windows_flash_script.bat
    else
        bootimg=$(find build/baserom/ out/${os_type}_${rom_version} -name "boot.img")
        mv -f $bootimg out/${os_type}_${rom_version}/boot_official.img
    fi

    if [[ -f "$ksu_bootimg_file" ]];then
        ksubootimg=$(basename "$ksu_bootimg_file")
        mv -f $ksu_bootimg_file out/${os_type}_${rom_version}/
        mv -f  devices/$base_product_device/dtbo_ksu.img out/${os_type}_${rom_version}/firmware-update/dtbo_ksu.img
        sed -i "s/boot_tv.img/$ksubootimg/g" out/${os_type}_${rom_version}/META-INF/com/google/android/update-binary
        sed -i "s/boot_tv.img/$ksubootimg/g" out/${os_type}_${rom_version}/windows_flash_script.bat
        sed -i "s/boot_tv.img/$ksubootimg/g" out/${os_type}_${rom_version}/mac_linux_flash_script.sh
        sed -i "s/dtbo_tv.img/dtbo_ksu.img/g" out/${os_type}_${rom_version}/META-INF/com/google/android/update-binary
        sed -i "s/dtbo_tv.img/dtbo_ksu.img/g" out/${os_type}_${rom_version}/windows_flash_script.bat
        sed -i "s/dtbo_tv.img/dtbo_ksu.img/g" out/${os_type}_${rom_version}/mac_linux_flash_script.sh
        sed -i '/^REM OFFICAL_BOOT_START/,/^REM OFFICAL_BOOT_END/d' out/${os_type}_${rom_version}/windows_flash_script.bat
        
    elif [[ -f "$custom_bootimg_file" ]];then
        custombootimg=$(basename "$custom_bootimg_file")
        mv -f $custom_bootimg_file out/${os_type}_${rom_version}/
        mv -f  devices/$base_product_device/dtbo_custom.img out/${os_type}_${rom_version}/firmware-update/dtbo_custom.img
        sed -i "s/boot_tv.img/$custombootimg/g" out/${os_type}_${rom_version}/META-INF/com/google/android/update-binary
        sed -i "s/boot_tv.img/$custombootimg/g" out/${os_type}_${rom_version}/windows_flash_script.bat
        sed -i "s/boot_tv.img/$custombootimg/g" out/${os_type}_${rom_version}/mac_linux_flash_script.sh
        sed -i "s/dtbo_tv.img/dtbo_custom.img/g" out/${os_type}_${rom_version}/META-INF/com/google/android/update-binary
        sed -i "s/dtbo_tv.img/dtbo_custom.img/g" out/${os_type}_${rom_version}/windows_flash_script.bat
        sed -i "s/dtbo_tv.img/dtbo_custom.img/g" out/${os_type}_${rom_version}/mac_linux_flash_script.sh
        
    fi

    find out/${os_type}_${rom_version} |xargs touch
    pushd out/${os_type}_${rom_version}/ >/dev/null || exit
    zip -r ${os_type}_${rom_version}.zip ./*
    mv ${os_type}_${rom_version}.zip ../
    popd >/dev/null || exit
    pack_timestamp=$(date +"%m%d%H%M")
    hash=$(md5sum out/${os_type}_${rom_version}.zip |head -c 10)
    if [[ $pack_type == "EROFS" ]] && [[ -f out/${os_type}_${rom_version}/$ksubootimg ]];then
        pack_type="ROOT_"${pack_type}
    fi
    mv out/${os_type}_${rom_version}.zip out/${os_type}_${rom_version}_${hash}_${port_product_model}_${pack_timestamp}_${pack_type}.zip
    sparkle "☕  that's that me espresso"
    green "Porting completed. Is it that sweet? I guess so."
    green "Output: "
    green "$(pwd)/out/${os_type}_${rom_version}_${hash}_${port_product_model}_${pack_timestamp}_${pack_type}.zip"
    yellow "Back up your data before you flash. Don't bring me to tears. 🥺"
fi
