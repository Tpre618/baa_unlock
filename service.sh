#!/system/bin/sh
MODDIR=${0%/*}
nohup sh "$MODDIR/daemon.sh" </dev/null >/dev/null 2>&1 &
