#!/system/bin/sh
# 后台守护：仅维护 smart_fv / smart_batt = 0（不降满充截止电压、不锁容量）
# 绝不杀进程、不停止任何系统服务；仅当值非 0 时才写入
D=/data/adb/baa_unlock
LOG=$D/module.log
mkdir -p "$D" 2>/dev/null

SF=/sys/class/xm_power/charger/smart_charge/smart_fv
SB=/sys/class/xm_power/charger/smart_charge/smart_batt

# 备份原值（只备份一次）
[ -f "$SF" ] && [ ! -f "$D/orig_smart_fv" ] && cat "$SF" > "$D/orig_smart_fv" 2>/dev/null
[ -f "$SB" ] && [ ! -f "$D/orig_smart_batt" ] && cat "$SB" > "$D/orig_smart_batt" 2>/dev/null

# 等待开机完成（最多 5 分钟超时，不会无限卡住）
i=0
while [ "$(getprop sys.boot_completed 2>/dev/null)" != "1" ]; do
  i=$((i+1))
  [ "$i" -ge 60 ] && break
  sleep 5
done
[ -f "$D/disable" ] && exit 0

echo "[$(date '+%m-%d %H:%M:%S')] daemon running, baa_svc=$(getprop init.svc.batteryantiaging 2>/dev/null), smart_fv=$(cat $SF 2>/dev/null), smart_batt=$(cat $SB 2>/dev/null)" >> "$LOG"

while true; do
  [ -f "$D/disable" ] && exit 0
  [ -f /data/adb/modules/baa_unlock/disable ] && exit 0
  for f in "$SF" "$SB"; do
    [ -f "$f" ] || continue
    v=$(cat "$f" 2>/dev/null)
    case "$v" in
      ''|*[!0-9]*) continue ;;
    esac
    [ "$v" = "0" ] || echo 0 > "$f" 2>/dev/null
  done
  sleep 60
done
