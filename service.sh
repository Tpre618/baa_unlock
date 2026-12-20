#!/system/bin/sh
# 开机后兜底：结束 BAA 进程，并把 smart_fv / smart_batt 保持在 0（不降满充截止电压、不锁容量）
MODDIR=${0%/*}
D=/data/adb/baa_unlock
LOG=$D/module.log
mkdir -p "$D"
until [ "$(getprop sys.boot_completed)" = "1" ]; do sleep 5; done
sleep 5
exec >>"$LOG" 2>&1
echo "[$(date '+%m-%d %H:%M:%S')] service start"
[ -f "$D/disable" ] && { echo "disabled by flag"; exit 0; }

pkill -f batteryantiaging-service 2>/dev/null

SF=/sys/class/xm_power/charger/smart_charge/smart_fv
SB=/sys/class/xm_power/charger/smart_charge/smart_batt
[ -f "$SF" ] && [ ! -f "$D/orig_smart_fv" ] && cat "$SF" > "$D/orig_smart_fv" 2>/dev/null
[ -f "$SB" ] && [ ! -f "$D/orig_smart_batt" ] && cat "$SB" > "$D/orig_smart_batt" 2>/dev/null

nohup sh "$MODDIR/daemon.sh" >/dev/null 2>&1 &
echo "service done"
