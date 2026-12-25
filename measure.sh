#!/system/bin/sh
MODDIR=$(dirname "$0")
cd "$MODDIR" || exit 1
. ./common.sh
case "$1" in
    on|resume)
        [ -f module.prop ] && [ ! -e disable ] && [ ! -e remove ] || exit 1
        [ "$1" = resume ] || touch "$D/measure" || exit 1
        nohup ./baa-guard record </dev/null >>"$D/module.log" 2>&1 &
        echo "容量采样已请求，使用 report 查看最新记录"
        ;;
    off)
        rm -f "$D/measure" || exit 1
        echo "容量采样已关闭，历史数据保留"
        ;;
    report)
        [ -s "$D/capacity.csv" ] || { echo "暂无容量数据"; exit 1; }
        awk -f report.awk "$D/capacity.csv"
        ;;
    stock)
        sh ./action.sh || exit 1
        [ "$(state)" = running ] || exit 1
        sh ./measure.sh on
        ;;
    test)
        touch "$D/measure" || exit 1
        rm -f "$D/disable" || exit 1
        echo "请重启，开机后按保护条件尝试暂停 BAA 并采样"
        ;;
    *) echo "用法：sh measure.sh on|off|report|stock|test"; exit 2 ;;
esac
