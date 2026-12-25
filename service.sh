#!/system/bin/sh
MODDIR=${0%/*}
if [ -f /data/adb/baa_unlock/measure ]; then
    nohup sh "$MODDIR/measure.sh" resume </dev/null >>/data/adb/baa_unlock/module.log 2>&1 &
fi
nohup sh "$MODDIR/daemon.sh" </dev/null >/dev/null 2>&1 &
