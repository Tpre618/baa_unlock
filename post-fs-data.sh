#!/system/bin/sh
# 屏蔽小米 BAA 电池防老化服务：不让它下发锁压/锁容策略
MODDIR=${0%/*}
D=/data/adb/baa_unlock
LOG=$D/module.log
mkdir -p "$D"
exec >>"$LOG" 2>&1
echo "[$(date '+%m-%d %H:%M:%S')] post-fs-data start"
[ -f "$D/disable" ] && { echo "disabled by flag"; exit 0; }

EMPTY=$MODDIR/empty
: > "$EMPTY"
for f in \
  /vendor/bin/hw/vendor.xiaomi.hardware.batteryantiaging-service \
  /vendor/etc/init/vendor.xiaomi.hardware.batteryantiaging-service.rc \
  /vendor/etc/vintf/manifest/vendor.xiaomi.hardware.batteryantiaging.xml; do
  [ -e "$f" ] || continue
  if mount --bind "$EMPTY" "$f" 2>/dev/null; then
    echo "bind ok: $f"
  else
    echo "bind fail: $f"
  fi
done

setprop ctl.stop batteryantiaging 2>/dev/null
setprop ctl.stop BAA-charger 2>/dev/null
pkill -f batteryantiaging-service 2>/dev/null
echo "post-fs-data done"
