#!/system/bin/sh
# OnePlus 8 Pro: let the big and prime cores ramp up a little slower and without
# predicted load, which saves battery. Runs in the Oplus fixcpufreqtest domain
# (from this file's label), which may write these nodes. Repeated every 10 min
# because the perf service can write its own values back.
P4=/sys/devices/system/cpu/cpufreq/policy4/schedutil
P7=/sys/devices/system/cpu/cpufreq/policy7/schedutil
sleep 30
while true; do
    echo 500  > $P4/up_rate_limit_us
    echo 1000 > $P7/up_rate_limit_us
    echo 0    > $P4/pl
    echo 0    > $P7/pl
    sleep 600
done
