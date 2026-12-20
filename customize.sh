#!/system/bin/sh
ui_print "- 小米电池解容（屏蔽 BAA）"
ui_print "- 屏蔽 vendor.xiaomi.hardware.batteryantiaging-service"
ui_print "- 保持 smart_fv=0、smart_batt=0，不改安全中心"
ui_print "- 低电量弹窗由安全中心 PowerSaveService 提供，本模块不触碰"
