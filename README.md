# baa_unlock

小米（HyperOS）电池解容模块：屏蔽 `vendor.xiaomi.hardware.batteryantiaging-service`（BAA 电池防老化服务），保持 `smart_fv=0`、`smart_batt=0`，避免系统按循环次数/SOH 降低满充截止电压和可用容量。

不修改安全中心（`com.miui.securitycenter`），因此低电量弹窗、低电量通知和关机倒计时保持正常。

## 适用

- 小米 / Redmi，HyperOS 4（实测机型：小米 15 `dada`，Android 17，SukiSU Ultra / KernelSU）
- 依赖节点：`/sys/class/xm_power/charger/smart_charge/smart_fv`、`smart_batt`
- 其他机型节点不存在时会自动跳过，不保证效果

## 安装

在 KernelSU / SukiSU Ultra / Magisk / APatch 中刷入 `baa_unlock.zip`，重启生效。

## 原理

- `post-fs-data.sh`：bind mount 空文件覆盖 BAA 的 HAL 二进制、init rc、vintf 清单，停止 `batteryantiaging` 服务并结束进程
- `service.sh` + `daemon.sh`：开机后持续把 `smart_fv`、`smart_batt` 写回 0
- `uninstall.sh`：卸载时还原备份的节点值；bind mount 随重启消失

## 文件

- `module.prop`
- `customize.sh`
- `post-fs-data.sh`
- `service.sh`
- `daemon.sh`
- `uninstall.sh`
- `baa_unlock.zip`（可直接刷入的包）

## 备注

- 本模块只做解容，不包含任何其他优化功能
- 解容后电池满充电压/可用容量恢复到设计窗口，发热和老化会略快，请自行权衡
- 日志：`/data/adb/baa_unlock/module.log`
