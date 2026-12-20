#!/system/bin/sh
# 后台守护：持续把 smart_fv / smart_batt 保持在 0
D=/data/adb/baa_unlock
SF=/sys/class/xm_power/charger/smart_charge/smart_fv
SB=/sys/class/xm_power/charger/smart_charge/smart_batt
while true; do
  [ -f "$D/disable" ] && exit 0
  for f in "$SF" "$SB"; do
    [ -f "$f" ] || continue
    v=$(cat "$f" 2>/dev/null)
    [ "$v" = "0" ] || echo 0 > "$f" 2>/dev/null
  done
  sleep 30
done
