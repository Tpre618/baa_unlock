#!/system/bin/sh
# service.sh：后台拉起守护（不阻塞开机脚本，不等待 boot_completed 死循环，不杀任何进程）
MODDIR=${0%/*}
nohup sh "$MODDIR/daemon.sh" >/dev/null 2>&1 &
exit 0
