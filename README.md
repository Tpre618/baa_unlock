# baa_unlock

> [!NOTE]
> 本仓库的代码、文档与发布由 **AI（DeepSeek）** 生成/完成。刷入前请自行审查代码与风险。

小米（HyperOS）电池解容模块：屏蔽 `vendor.xiaomi.hardware.batteryantiaging-service`（BAA 电池防老化服务），保持 `smart_fv=0`、`smart_batt=0`，避免系统按循环次数/SOH 下发满充截止电压下调或容量保护策略。

不修改安全中心（`com.miui.securitycenter`），因此低电量弹窗、低电量通知保持正常。

> [!WARNING]
> **请勿使用 v1.0.0！** v1.0.0 存在 `pkill` 强杀 BAA 进程、停止 `BAA-charger`、用空文件覆盖 VINTF XML、挂载命名空间不一致等缺陷，在部分设备/环境下会导致软重启循环或卡米。请使用 **v1.1.0 及以上版本**。

[![Release](https://img.shields.io/github/v/release/Tpre618/baa_unlock)](https://github.com/Tpre618/baa_unlock/releases)

实测环境：Xiaomi 15（24129PN74C，`dada`），HyperOS 4.0.5.0.XOCCNXM，Android 17，SukiSU Ultra / KernelSU。

## 功能与原理

- `post-fs-data.sh`：
  - 用合法内容的桩文件（空 XML manifest、注释 RC、空二进制）bind mount 覆盖 BAA 的 HAL 二进制、init rc、vintf 清单；
  - 优先通过 `nsenter -t 1 -m` 在 PID 1（init）的挂载命名空间挂载，避免命名空间隔离导致屏蔽失效；
  - 只对名字带老化语义的服务执行 `setprop ctl.stop` 优雅停机，**不强杀任何进程**，**绝不停用 `BAA-charger` 等充电协商服务**。
- `service.sh` / `daemon.sh`：后台守护，仅当 `smart_fv` / `smart_batt` 非 0 时写回 0（60 秒一次），不等待/阻塞开机脚本，不杀进程。
- `uninstall.sh`：解除 bind 挂载、还原备份的节点值并清理数据目录；bind 挂载本身随重启消失。

## 能力边界（重要）

- 本模块阻止 BAA 继续下发降压/容量保护策略，**不会伪造或直接修改 `charge_full` 容量数字**。
- 在电池循环次数极少、BAA 尚未触发降压策略的机器上（例如 `smart_fv` 本来就为 0），装完后数值上不会有明显变化，作用主要是防止后续老化锁压。
- 解容后电池满充电压窗口恢复设计值，发热和老化可能略快，请自行权衡。

## 安装

1. 从 [Releases](https://github.com/Tpre618/baa_unlock/releases) 下载最新 `baa_unlock.zip`（v1.1.0+）
2. 在 KernelSU / SukiSU Ultra / Magisk / APatch 中刷入 zip
3. 重启生效

## 验证

```sh
su -c 'getprop init.svc.batteryantiaging'   # 应为 stopped
su -c 'ps -A | grep batteryantiaging'       # 应无输出
su -c 'cat /sys/class/xm_power/charger/smart_charge/smart_fv'   # 应为 0
su -c 'cat /sys/class/xm_power/charger/smart_charge/smart_batt' # 应为 0
```

日志：`/data/adb/baa_unlock/module.log`

## 卸载与救砖

- 正常卸载：在模块管理器中卸载 `baa_unlock` 并重启；`uninstall.sh` 会解除挂载并还原节点值。
- 若刷入后无法正常开机：进入 Recovery 删除 `/data/adb/modules/baa_unlock` 目录，或使用 Root 管理器的安全模式禁用模块后重启。bind 挂载本身在重启后不会保留。

## 备注

- 其他机型若 `/vendor/etc/init/` 路径或 `smart_fv` 节点不同，脚本会自动跳过不存在的文件/节点，不保证效果。
