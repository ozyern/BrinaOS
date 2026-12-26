@echo off
cls
setlocal enabledelayedexpansion
cd /d "%~dp0"
TITLE Short n Sweet Flash Script
color 3f
echo.
if exist "super.zst" (
    echo. Unpacking super.img... grab an espresso, this takes a sec
    bin\windows\zstd.exe --rm -d super.zst -o super.img
    if not "%errorlevel%" == "0" (
        echo. Conversion failed - that is not sweet. Press any key to exit
        pause >nul 2>nul
        exit
    )
)

echo.
echo. 1. Keep your data - nonsense-free dirty flash
echo.
echo. 2. Wipe data - a clean slate, like it never happened
echo.
set /p input=Pick one, babe - Enter = 1: 

echo.
echo. Checking the device... boot into bootloader and make sure it is device_code
echo.

:: Read the device code
set "product="
for /f "tokens=2 delims=: " %%i in ('bin\windows\fastboot.exe %* getvar product 2^>^&1 ^| findstr /r /c:"^product: "') do set "product=%%i"

:: Expected device code
set "expected_device=device_code"

:: Messages
set "msg_mismatch=Wrong phone, wrong package. Bed chem denied."
set "msg_continue=Do you want to continue anyway? (y/n): "
set "msg_abort=Called it off. Nothing was flashed."
set "msg_continue_process=Your call, babe. Carrying on..."

:: Does it match?
if not defined product (
    echo %msg_mismatch%
    echo %msg_abort%
    exit /B 1
)
if /i "!product!" neq "%expected_device%" (
    echo %msg_mismatch%
    echo %msg_abort%
    exit /B 1
)

echo.
echo. 1. KernelSU boot.img - a little extra espresso
echo.
echo. 2. Stock boot.img - short n sweet
echo.
set /p kernel=Pick one, babe - Enter = 1: 

set "flash_boot=%~dp0boot_official.img"
set "flash_dtbo=%~dp0firmware-update\dtbo.img"
if "%kernel%"=="1" (
    if exist "%~dp0boot_ksu.img" (
        set "flash_boot=%~dp0boot_ksu.img"
        set "flash_dtbo=%~dp0firmware-update\dtbo_ksu.img"
    )
)
if not exist "%~dp0super.img" (
    echo super.img is missing. Taste - it is not in the package.
    exit /B 1
)
if not exist "!flash_boot!" (
    echo The boot image is missing - nothing to flash.
    exit /B 1
)
if not exist "!flash_dtbo!" (
    echo The dtbo image is missing - nothing to flash.
    exit /B 1
)
if "%kernel%"=="1" (
    echo. Flashing the custom kernel...

    if exist "%~dp0boot_ksu.img" (
        bin\windows\fastboot.exe flash boot "%~dp0boot_ksu.img" || exit /B 1
        bin\windows\fastboot.exe flash dtbo "%~dp0firmware-update/dtbo_ksu.img" || exit /B 1
    ) else (
		echo. No boot_ksu.img in the package - flashing the stock kernel instead

        bin\windows\fastboot.exe flash boot "%~dp0boot_official.img" || exit /B 1
        bin\windows\fastboot.exe flash dtbo "%~dp0firmware-update/dtbo.img" || exit /B 1
    )
) else (
    bin\windows\fastboot.exe flash boot "%~dp0boot_official.img" || exit /B 1
    bin\windows\fastboot.exe flash dtbo "%~dp0firmware-update/dtbo.img" || exit /B 1
)

REM firmware

bin\windows\fastboot.exe erase super || exit /B 1
bin\windows\fastboot.exe reboot bootloader || exit /B 1
ping 127.0.0.1 -n 5 >nul 2>nul
bin\windows\fastboot.exe flash super "%~dp0super.img" || exit /B 1
if "%input%" == "2" (
	echo. Wiping data... out with the old, please wait
	bin\windows\fastboot.exe erase userdata || exit /B 1
	bin\windows\fastboot.exe erase metadata || exit /B 1
)
REM SET_ACTION_SLOT_A_BEGIN
echo. Setting slot A active. Please, please, please do not reboot or unplug the cable - it could brick the phone.
bin\windows\fastboot.exe set_active a || exit /B 1

REM SET_ACTION_SLOT_A_END

bin\windows\fastboot.exe reboot || exit /B 1

echo. All done - that is that me espresso. If the phone does not reboot on its own, reboot it manually. Press any key to exit.
pause
exit
