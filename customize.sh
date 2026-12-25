#!/system/bin/sh
[ "$(getprop ro.product.cpu.abi)" = arm64-v8a ] || abort "仅支持 arm64"
( . "$MODPATH/common.sh" && compatible ) || abort "请检查机型、BAA 服务定义和电池接口"
if [ -d /data/adb/modules/baa_unlock ]; then
    grep -Eqx 'versionCode=[345]' /data/adb/modules/baa_unlock/module.prop || abort "请先卸载旧版并重启"
elif [ "$(getprop init.svc.batteryantiaging)" != running ]; then
    abort "请先恢复 BAA 服务"
fi
[ ! -e /data/adb/baa_unlock/orig_smart_fv ] && [ ! -e /data/adb/baa_unlock/orig_smart_batt ] || abort "旧版备份待核对"
set_perm_recursive "$MODPATH" 0 0 0755 0644
for script in "$MODPATH"/*.sh; do set_perm "$script" 0 0 0755; done
[ -f "$MODPATH/report.awk" ] || abort "缺少容量报告脚本"
set_perm "$MODPATH/baa-guard" 0 0 0755
ui_print "已准备 BAA v1.3.0，重启后检查运行条件"
