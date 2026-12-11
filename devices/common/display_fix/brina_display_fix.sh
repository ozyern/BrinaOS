#!/system/bin/sh
# BrinaOS display_fix: for replacement (third-party) LCD panels.
# 60 Hz lock, vivid colour mode, touch game mode.
#
# These panels pretend to be the stock Samsung AMOLED but only scan out at
# 60 Hz (sde-crtc-0/measured_fps stays at 60 while SurfaceFlinger runs at
# 120). Android then paces every frame for 120 Hz against a 60 Hz panel:
# ~97% janky frames, 32 ms median. Running SurfaceFlinger at 60 Hz gives
# 0.2% jank / 11 ms on the same scroll. Re-applied on every boot because
# picking "High" in Settings > Display brings 120 Hz back.

while [ "$(getprop sys.boot_completed)" != "1" ]; do
    sleep 1
done

# ColorOS's own refresh-rate setting first (2 = standard / 60 Hz): its
# observer rewrites peak_refresh_rate shortly after this changes, so pin the
# rate afterwards and re-check until it sticks.
settings put secure oplus_customize_screen_refresh_rate 2
i=0
while [ $i -lt 10 ]; do
    sleep 2
    settings put system min_refresh_rate 60.0
    case "$(settings get system peak_refresh_rate)" in
        60*) [ $i -ge 2 ] && break ;;
        *) settings put system peak_refresh_rate 60.0 ;;
    esac
    i=$((i+1))
done

# Colour: the stock profile (oplus_customize_color_mode 1, sRGB) looks flat
# and washed out on these LCDs; mode 0 (vivid) looks right.
settings put secure oplus_customize_color_mode 0

# Touch: the panel has no high report-rate mode (high_frame_support:0), but
# game mode lowers the touch controller's filtering / latency.
[ -w /proc/touchpanel/game_switch_enable ] && echo 1 > /proc/touchpanel/game_switch_enable

setprop sys.brina.display_fix applied

# ColorOS's RefreshRate service rewrites peak_refresh_rate to 120 later on
# (keyguard window votes, "COURSE[;keyguardShown]"), long after the loop above
# has finished. Keep pinning it: one settings read every 10 s.
while true; do
    sleep 10
    case "$(settings get system peak_refresh_rate)" in
        60*) ;;
        *) settings put system peak_refresh_rate 60.0 ;;
    esac
done
