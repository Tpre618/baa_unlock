#!/system/bin/sh
MODDIR=${0%/*}
. "$MODDIR/common.sh"

inactive() {
    [ -e "$D/disable" ] || [ -e "$MODDIR/disable" ] || [ -e "$MODDIR/remove" ] || [ ! -f "$MODDIR/module.prop" ]
}

[ "$(getprop ro.product.device)" = dada ] || exit 0
compatible || { log "skip: interface changed"; exit 0; }
[ "$(getprop ro.boot.mode)" != charger ] || exit 0
tries=0
until [ "$(getprop sys.boot_completed)" = 1 ]; do
    inactive && exit 0
    tries=$((tries + 1))
    [ "$tries" -lt 150 ] || exit 0
    sleep 2
done
sleep 15
exec 9>"$D/lock"
flock -n 9 9>&9 || exit 0
inactive && exit 0
if [ -f "$D/module.log" ] && [ "$(stat -c %s "$D/module.log")" -gt 1048576 ]; then
    mv "$D/module.log" "$D/previous.log" || exit 1
fi
if [ "$(cat "$D/owner" 2>/dev/null)" = "$BOOT" ]; then
    restore
    exit $?
fi
cd "$MODDIR" || exit 1
[ "$(state)" = running ] || { log "skip: BAA unavailable"; exit 0; }
reason=$(./baa-guard check) || { log "skip: $reason"; exit 0; }
trap 'restore' EXIT
trap 'exit 1' HUP INT TERM
echo "$BOOT" > "$D/owner" || exit 1
setprop ctl.stop batteryantiaging || { log "stop rejected"; exit 1; }
wait_for_state stopped || { log "stop not confirmed"; exit 1; }
log "paused; native guard active"
reason=$(./baa-guard watch 2>> "$D/module.log")
result=$?
restore || exit 1
trap - EXIT
log "guard exited ($result): $reason"
if [ "$reason" = "temperature guard" ] && [ -f "$D/measure" ]; then
    ./baa-guard thermal-event || log "temperature event unavailable"
fi
