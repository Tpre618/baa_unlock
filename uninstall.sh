#!/system/bin/sh
# 卸载时：解除 bind 挂载、还原备份的 smart_fv / smart_batt、清理数据目录
D=/data/adb/baa_unlock
SF=/sys/class/xm_power/charger/smart_charge/smart_fv
SB=/sys/class/xm_power/charger/smart_charge/smart_batt

for f in \
  /vendor/bin/hw/vendor.xiaomi.hardware.batteryantiaging-service \
  /vendor/etc/init/vendor.xiaomi.hardware.batteryantiaging-service.rc \
  /vendor/etc/vintf/manifest/vendor.xiaomi.hardware.batteryantiaging.xml; do
  if grep -q " ${f} " /proc/mounts 2>/dev/null; then
    umount "$f" 2>/dev/null || { command -v nsenter >/dev/null 2>&1 && nsenter -t 1 -m -- umount "$f" 2>/dev/null; }
  fi
done

[ -f "$D/orig_smart_fv" ] && [ -f "$SF" ] && cat "$D/orig_smart_fv" > "$SF" 2>/dev/null
[ -f "$D/orig_smart_batt" ] && [ -f "$SB" ] && cat "$D/orig_smart_batt" > "$SB" 2>/dev/null
rm -rf "$D"
exit 0
