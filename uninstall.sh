#!/system/bin/sh
MODDIR=${0%/*}
sh "$MODDIR/action.sh" || exit 1
rm -f /data/adb/baa_unlock/disable
