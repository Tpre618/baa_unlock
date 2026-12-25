# 小米 15 BAA 解容测试 v1.2.1

适配 Xiaomi 15（dada，arm64）。真机环境为 Android 17、HyperOS OS4.0.5.0.XOCCNXM、SukiSU Nova。支持单独安装，其他机型及管理器的兼容性待验证。暂停服务能否改变可用容量，需要在相同充电条件下实测。

[下载 v1.2.1 刷机包](https://github.com/Tpre618/baa_unlock/releases/download/v1.2.1/baa_unlock-v1.2.1.zip) · [查看版本记录](https://github.com/Tpre618/baa_unlock/releases)

## v1.2.1 验证范围

- Xiaomi 15 已验证开机自动暂停、管理器操作恢复、原生监测和 CSV 调试采样。原生程序负责读取电池节点，Shell 负责启动和恢复。
- 测试设备另装有充电模块。单独安装逻辑及温度边界使用模拟数据测试，其他固件需复核接口。
- 设备重启后报告的满充容量仍为 4895 mAh。电量计学习值与设计值的差异有多种原因，当前数据不足以证明存在固定的锁容比例或容量提升。

> [!WARNING]
> 暂停厂商电池防老化服务可能影响充电保护与电池寿命。建议先熟悉恢复操作。请勿刷入历史版本 v1.0.0。

## 安装与恢复

使用 SukiSU 安装 baa_unlock-v1.2.1.zip，重启后生效。支持从 v1.2.0 直接升级，更早版本应先卸载并重启，确认原厂 BAA 服务恢复。已暂停测试的用户升级后仍会保留停用标记。

点击模块操作可恢复服务并暂停测试。要恢复测试，使用 Root 删除 /data/adb/baa_unlock/disable 后重启。卸载后重启可恢复系统默认启动流程，日志留在 /data/adb/baa_unlock。启动异常时可以使用管理器安全模式停用模块。

## 工作方式

开机完成 15 秒后检查一次。仅当电池健康状态为 Good、温度处于 15°C 至低于 40°C、smart_fv、smart_batt、batt_safe_lvl 和 batt_safe_vlim 均为零且 BAA 正在运行时，尝试暂停 batteryantiaging。电池节点只读。保留原厂 vendor 文件及 BAA-charger 服务。

Shell 负责一次性启动、加锁和恢复。原生进程使用 poll 监听驱动提供的温度和充电状态事件，用 inotify 监听模块停用标记。驱动可能不发通知，每 5 秒复核保护条件。使用普通超时，系统深睡时不会设置唤醒闹钟。保护条件变化、接口读取失败、服务重启、模块停用或原生监测退出时，Shell 尝试恢复 BAA。若管理进程和监测进程被同时强杀，请点模块操作或重启。

## 日常与调试

日常模式只记录启动、退出和恢复等事件到 module.log。在 Root 终端执行下方命令开启详细采样。运行期间约每分钟记录一条 samples.csv，达到 1 MiB 后停止追加，归档移走该文件后可继续采样。温度单位为 0.1°C，容量及电荷单位为 µAh。

    touch /data/adb/baa_unlock/debug

关闭采样后保留已记录数据。

    rm -f /data/adb/baa_unlock/debug

## 从源码构建

使用 Android NDK r29 的 LLVM 工具链，在源码目录运行以下命令。Windows PowerShell 需将包含逗号的参数加引号。

    clang --target=aarch64-linux-android28 -std=gnu11 -Os -Wall -Wextra -Werror '-Wl,-z,max-page-size=16384' '-Wl,-s' -o baa-guard guard.c

将 module.prop、全部 .sh 文件和 baa-guard 放在 ZIP 根目录，使用 LF 换行。源码包供查阅和编译，刷机请选安装包。
