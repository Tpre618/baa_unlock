<h1 align="center">BAA Unlock</h1>
<p align="center">小米 15 · HyperOS 电池防老化服务测试模块</p>
<p align="center">
  <a href="https://github.com/Tpre618/baa_unlock/releases/download/v1.2.1/baa_unlock-v1.2.1.zip"><strong>下载刷机包 v1.2.1</strong></a> ·
  <a href="https://github.com/Tpre618/baa_unlock/releases/tag/v1.2.1">更新说明与校验值</a> ·
  <a href="#恢复原厂服务">恢复原厂服务</a>
</p>

BAA Unlock 可临时暂停小米的电池防老化服务（BAA），方便在相同充电条件下对比可用容量。模块可单独安装，只读取电池节点，保留原厂服务文件和关机充电服务 `BAA-charger`。

> [!WARNING]
> 暂停 BAA 可能影响充电保护和电池寿命。当前实测尚未证实可用容量提升。请避开有缺陷的 v1.0.0。

## 安装

仅适配 **小米 15**（`dada`，arm64）。真机测试环境为 HyperOS `OS4.0.5.0.XOCCNXM`、Android 17 和 SukiSU Nova。

1. 下载 [baa_unlock-v1.2.1.zip](https://github.com/Tpre618/baa_unlock/releases/download/v1.2.1/baa_unlock-v1.2.1.zip)，在 SukiSU Nova 的模块页从本地安装。
2. 重启手机。系统启动完成约 15 秒后，模块会检查一次电池状态。条件满足时自动暂停 BAA。
3. 在 Root 终端运行下面两条命令，对照本次开机的日志确认状态。

```sh
getprop init.svc.batteryantiaging
tail -n 5 /data/adb/baa_unlock/module.log
```

| 服务状态 | 最近日志 | 含义 |
| --- | --- | --- |
| `stopped` | `paused; native guard active` | BAA 已暂停，模块已启动监测 |
| `running` | `skip: …` | 本次启动跳过测试，具体原因见日志 |
| `running` | `restored running` | 原厂服务已恢复 |

**旧版升级**　v1.2.0 可直接覆盖安装，已有的暂停标记会保留。更早版本请先卸载并重启，确认服务状态为 `running` 后再安装。

## 恢复原厂服务

在模块页点击 **操作**，看到 `测试已暂停。BAA running` 即表示恢复成功。暂停状态会跨重启保留，恢复失败时请重启并复查服务状态。

- **重新开始测试**　用 Root 终端执行 `rm -f /data/adb/baa_unlock/disable`，然后重启。
- **卸载模块**　在管理器中卸载并重启。日志保留在 `/data/adb/baa_unlock/`。
- **无法正常开机**　通过管理器安全模式停用模块。

## v1.3.0 容量对照测试

[下载 v1.3.0 测试包](https://github.com/Tpre618/baa_unlock/raw/refs/heads/main/baa_unlock.zip) · 支持从 v1.2.0 和 v1.2.1 覆盖安装，重启后生效。顶部的 v1.2.1 仅支持调试采样。

在 Root 终端选择一组，尽量让两组使用相同的充电器、环境温度和负载。

```sh
cd /data/adb/modules/baa_unlock
sh measure.sh stock   # 恢复原厂 BAA 并启动采样
```

在 10%～15% 开始充电，保持开机，等报告出现“满充”后拔线，连续放电到 15%。再切换到另一组，重启后重复同样的流程。

```sh
cd /data/adb/modules/baa_unlock
sh measure.sh test    # 准备暂停组，执行后需重启
```

| 命令 | 用途 |
| --- | --- |
| `sh measure.sh on` | 保持当前服务状态，开始采样 |
| `sh measure.sh report` | 读取历史记录并计算两组均值差 |
| `sh measure.sh off` | 关闭采样，保留数据和当前服务状态 |

独立采样默认关闭。开启后跨重启保留，约每分钟采样一次，深睡期间可能延后。数据保存在 `/data/adb/baa_unlock/capacity.csv`，达到 8 MiB 时停止。先关闭采样，移走旧文件后再开启即可重新记录。

**温度达到 40°C 或低于 15°C 时**，模块尝试恢复原厂服务，采样继续。本次开机内保持原厂接管。`stock` 表示主动选择原厂组，`paused` 表示模块已暂停服务，`fallback` 表示原厂服务正在运行且未主动选择原厂组。混合策略、保护接管、温度模拟、高于 15% 起充或采样中断的记录只供观察。

连续观察到 100% 且 `Full` 至少 45 秒才确认满充。报告以最后一次满充到首次采到 15% 的电荷计数差估算 mAh，并按相邻读数的平均电压加权估算 Wh。中途补电、跳过 15%、间隔超过 30 分钟或采样进程重启会影响对照资格。电量计重新学习可能改变估算值，建议对照多轮结果。

## 运行机制

启动时要求 BAA 正在运行，电池健康状态为 `Good`，温度满足 **15°C ≤ 电池温度 < 40°C**，且 `smart_fv`、`smart_batt`、`batt_safe_lvl` 和 `batt_safe_vlim` 均为零。

测试期间，原生进程通过 `poll` 监听温度和充电状态，通过 `inotify` 监听停用标记。部分驱动会漏报事件，因此每 **5 秒**复查一次。超时检查使用普通定时等待，深睡时不会设置唤醒闹钟。

保护条件变化、读取失败、BAA 自行重启、模块停用或监测退出时，管理脚本会尝试恢复服务。若管理脚本与监测进程同时被强制终止，请手动点击 **操作** 或重启。

<details>
<summary>实测记录与验证范围</summary>

小米 15 真机已验证开机暂停、手动恢复、原生监测和 CSV 采样。测试机同时安装了充电模块，单独使用的逻辑和温度边界通过模拟数据验证。

重启后电量计报告的满充容量仍为 4895 mAh。该数值是电量计的学习值，单次读数无法确定锁容比例。其他固件和管理器的兼容性待验证。

</details>

<details>
<summary>调试采样与日志</summary>

默认仅将关键事件写入 `/data/adb/baa_unlock/module.log`。在 Root 终端执行以下命令开启采样。

```sh
touch /data/adb/baa_unlock/debug
```

监测期间约每分钟追加一条到同目录的 `samples.csv`。温度单位为 0.1°C，容量和电荷单位为 µAh。文件达到 1 MiB 后停止追加，移走文件即可继续采样。

执行以下命令停止采样并保留已有记录。

```sh
rm -f /data/adb/baa_unlock/debug
```

</details>

<details>
<summary>从源码构建</summary>

将 Android NDK r29 的 LLVM 工具链加入 PATH，在仓库根目录运行以下命令。PowerShell 下请保留带逗号参数的引号。

```sh
clang --target=aarch64-linux-android28 -std=gnu11 -Os -Wall -Wextra -Werror '-Wl,-z,max-page-size=16384' '-Wl,-s' -o baa-guard guard.c
```

将 `module.prop`、`report.awk`、全部 `.sh` 文件和 `baa-guard` 放在 ZIP 根目录。文本文件使用 LF 换行。

</details>
