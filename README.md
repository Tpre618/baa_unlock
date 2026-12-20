# baa_unlock

> [!NOTE]
> 本仓库的代码、文档与发布由 **AI（DeepSeek）** 生成/完成（2026-12-20）。刷入前请自行审查代码与风险。

小米（HyperOS）电池解容模块：屏蔽 `vendor.xiaomi.hardware.batteryantiaging-service`（BAA 电池防老化服务），保持 `smart_fv=0`、`smart_batt=0`，避免系统按循环次数/SOH 降低满充截止电压和可用容量。

不修改安全中心（`com.miui.securitycenter`），因此低电量弹窗、低电量通知和关机倒计时保持正常。

[![Release](https://img.shields.io/github/v/release/Tpre618/baa_unlock)](https://github.com/Tpre618/baa_unlock/releases)

实测环境：Xiaomi 15（24129PN74C，`dada`），HyperOS 4.0.5.0.XOCCNXM，Android 17，SukiSU Ultra / KernelSU。

## 功能

- 屏蔽 BAA 电池防老化服务（HAL 二进制、init rc、vintf 清单）
- 保持 `smart_fv=0`、`smart_batt=0`，不降满充截止电压、不锁容量
- 不改安全中心，保留低电量弹窗（低于 20% / 10% 弹窗，5% 通知）

## 原理

- `post-fs-data.sh`：bind mount 空文件覆盖 BAA 的 HAL 二进制、init rc、vintf 清单，停止 `batteryantiaging` 服务并结束进程
- `service.sh` + `daemon.sh`：开机后持续把 `smart_fv`、`smart_batt` 写回 0
- `uninstall.sh`：卸载时还原备份的节点值；bind mount 随重启消失

## 安装

1. 从 [Releases](https://github.com/Tpre618/baa_unlock/releases) 下载 `baa_unlock.zip`
2. 在 KernelSU / SukiSU Ultra / Magisk / APatch 中刷入 zip
3. 重启生效

## 验证

```sh
su -c 'getprop init.svc.batteryantiaging'   # 应为 stopped
su -c 'cat /sys/class/xm_power/charger/smart_charge/smart_fv'   # 应为 0
su -c 'cat /sys/class/xm_power/charger/smart_charge/smart_batt' # 应为 0
```

日志：`/data/adb/baa_unlock/module.log`

## 卸载

在模块管理器中卸载 `baa_unlock` 并重启即可恢复原样。

## 备注

- 本模块只做解容，不包含任何其他优化功能
- 解容后电池满充电压/可用容量恢复到设计窗口，发热和老化会略快，请自行权衡
- 其他机型节点不存在时会自动跳过，不保证效果
