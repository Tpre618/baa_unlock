#!/system/bin/sh
MODDIR=${0%/*}
. "$MODDIR/common.sh"
touch "$D/disable" || exit 1
exec 9>"$D/lock"
timeout 30 flock 9 9>&9 || { echo "等待监测退出超时，请复查日志"; exit 1; }
restore || { echo "恢复失败，请重启"; exit 1; }
echo "测试已暂停。BAA $(state)"
