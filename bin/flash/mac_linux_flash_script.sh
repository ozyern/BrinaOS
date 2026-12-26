#!/bin/bash

clear
cd "$(dirname "$0")" || exit 1
echo
echo "1. Keep your data   (nonsense-free dirty flash)"
echo
echo "2. Wipe data        (a clean slate, like it never happened)"
echo
read -p "Pick one, babe (Enter = 1): " input
pdapt=$(command -v apt | grep "apt")
if [ -n "$pdapt" ];then
	echo -n "]0;mac_linux_flash_script"
fi
pdfastboot=$(command -v fastboot | grep "fastboot")
if [ ! -n "$pdfastboot" ];then
	if [ ! -n "$pdapt" ];then
		sudo brew install android-platform-tools
	else
		sudo apt install fastboot -y
	fi
else
	echo "fastboot is already here - feather light, let us go"
fi

fastboot_path=$(which fastboot)
if [ -n "$fastboot_path" ]; then
  export ANDROID_PRODUCT_OUT=$(dirname "$fastboot_path")
fi

pdzstd=$(command -v zstd | grep "zstd")
if [ ! -n "$pdzstd" ];then
	if [ ! -n "$pdapt" ];then
		sudo brew install zstd
	else
		sudo apt install zstd -y
	fi
else
	echo "zstd is already here"
fi
 
if [ -f "super.zst" ];then
	echo "Unpacking super.img... grab an espresso, this takes a sec"
	zstd --rm -d super.zst -o super.img
	if [ $? -ne 0 ]; then
		echo "Conversion failed - that is not sweet. Exiting in 2s"
		exit 1
	fi
fi

if [ ! -f "super.img" ]; then
	echo "super.img is missing. Taste - it is not in the package."
	exit 1
fi

echo "Checking the device... boot into bootloader and make sure it is device_code"

if ! device_info="$(fastboot "$@" getvar product 2>&1)"; then
	device_info=""
fi
device_product="$(printf '%s\n' "$device_info" | sed -n 's/^product:[[:space:]]*//p' | head -n 1)"
if [ "$device_product" != "device_code" ]; then
	echo "Wrong phone, wrong package - this build is only for device_code. Bed chem denied."
	exit 1 
fi

if [ -f "boot_tv.img" ]; then
	if [ ! -f "firmware-update/dtbo_tv.img" ]; then
		echo "Custom dtbo image is missing - cannot flash the custom kernel."
		exit 1
	fi
else
	if [ ! -f "boot_official.img" ] || [ ! -f "firmware-update/dtbo.img" ]; then
		echo "Stock boot or dtbo image is missing - nothing to flash."
		exit 1
	fi
fi

# firmware
set -e

fastboot reboot bootloader
fastboot erase super
sleep 5

if [ -f "boot_tv.img" ]; then
	echo "Flashing the custom kernel..."
	fastboot flash boot_a boot_tv.img
	fastboot flash boot_b boot_tv.img
	fastboot flash dtbo_a firmware-update/dtbo_tv.img
	fastboot flash dtbo_b firmware-update/dtbo_tv.img
else
	echo "Flashing the stock kernel..."
	fastboot flash boot_a boot_official.img
	fastboot flash boot_b boot_official.img
	fastboot flash dtbo_a firmware-update/dtbo.img
	fastboot flash dtbo_b firmware-update/dtbo.img
fi
fastboot flash super super.img
if [ ! -n "$input" ];then
	echo
elif [ "$input" -eq "2" ];then
	echo "Wiping data... out with the old, please wait"
	fastboot erase userdata
	fastboot erase metadata
elif [ "$input" -eq "1" ];then
	echo
fi
# SET_ACTION_SLOT_A_BEGIN
echo "Setting slot A active. Please, please, please do not reboot or unplug the cable - it could brick the phone."
fastboot set_active a
# SET_ACTION_SLOT_A_END

fastboot reboot

echo "All done - that is that me espresso. If the phone does not reboot on its own after a while, reboot it manually."
exit 0
