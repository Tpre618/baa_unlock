#!/system/bin/sh
# 卸载时还原备份的 smart_fv / smart_batt；bind mount 随重启消失
D=/data/adb/baa_unlock
SF=/sys/class/xm_power/charger/smart_charge/smart_fv
SB=/sys/class/xm_power/charger/smart_charge/smart_batt
[ -f "$D/orig_smart_fv" ] && [ -f "$SF" ] && cat "$D/orig_smart_fv" > "$SF" 2>/dev/null
[ -f "$D/orig_smart_batt" ] && [ -f "$SB" ] && cat "$D/orig_smart_batt" > "$SB" 2>/dev/null
rm -rf "$D"
