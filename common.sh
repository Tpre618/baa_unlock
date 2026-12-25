#!/system/bin/sh
umask 077
D=/data/adb/baa_unlock
BAT=/sys/class/power_supply/battery
SMART=/sys/class/xm_power/charger/smart_charge

mkdir -p "$D" || exit 1
chmod 700 "$D" || exit 1
BOOT=$(cat /proc/sys/kernel/random/boot_id) || exit 1

log() {
    echo "$(date '+%F %T') $*" >> "$D/module.log"
}

state() { getprop init.svc.batteryantiaging; }

wait_for_state() {
    count=0
    while [ "$count" -lt 10 ]; do
        [ "$(state)" = "$1" ] && return 0
        sleep 1
        count=$((count + 1))
    done
    [ "$(state)" = "$1" ]
}

restore() {
    [ "$(cat "$D/owner" 2>/dev/null)" = "$BOOT" ] || return 0
    if [ "$(state)" != running ]; then
        setprop ctl.start batteryantiaging
    fi
    if wait_for_state running; then
        rm -f "$D/owner"
        log "restored running"
    else
        log "restore failed; reboot required"
        return 1
    fi
}

compatible() {
    [ "$(getprop ro.product.device)" = dada ] || return 1
    grep -q '^service batteryantiaging /vendor/bin/hw/vendor.xiaomi.hardware.batteryantiaging-service$' /vendor/etc/init/vendor.xiaomi.hardware.batteryantiaging-service.rc || return 1
    for file in "$BAT/health" "$BAT/temp" "$BAT/status" "$SMART/smart_fv" "$SMART/smart_batt" "$SMART/batt_safe_lvl" "$SMART/batt_safe_vlim"; do
        [ -r "$file" ] || return 1
    done
    command -v flock >/dev/null && command -v timeout >/dev/null
}
