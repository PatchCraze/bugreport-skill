---
name: battery-historian
description: This skill should be used when the user asks to "analyze battery", "battery drain", "bugreport analysis", "power analysis", "wakelock analysis", "battery stats", "battery historian", "power consumption", "battery usage", "wake lock", "alarm manager", "分析电池", "电池耗电", "耗电分析", "bugreport分析", "功耗分析", "wakelock分析", "唤醒锁", "电池统计", "电量分析", "耗电异常", "待机耗电", "后台耗电", or wants to diagnose excessive battery drain, identify power-hungry apps, or analyze wakelock/alarm patterns from Android bugreports.
---

# Battery Historian / Bugreport Analysis / 电池与 Bugreport 分析

Analyze Android battery consumption and power behavior from bugreports and `dumpsys batterystats` output. Identify top power consumers, excessive wakelocks, abnormal alarm frequencies, and network/GPS drain. Supports live bugreport capture from adb, analysis of pre-existing bugreport files, and visual analysis of user-provided battery graph screenshots.

从 bugreport 和 `dumpsys batterystats` 输出分析 Android 电池消耗和功耗行为。识别耗电大户、异常唤醒锁、异常闹钟频率和网络/GPS 耗电。支持 adb 实时抓取 bugreport、分析已有 bugreport 文件，以及分析用户提供的电池曲线截图。

## Prerequisites / 前置条件

| Tool / 工具 | Required / 必需 | Check Command / 检查命令 |
|---|---|---|
| `adb` | Always / 始终 | `adb devices` |
| `unzip` | For bugreport zips / 解压 bugreport | `unzip -v` |
| `battery-historian` (optional) | For HTML report / 生成 HTML 报告 | `historian -version` |

## Workflow / 工作流程

Use `TodoWrite` to track steps so the user can see progress.
使用 `TodoWrite` 跟踪步骤，方便用户查看进度。

### 1. Confirm inputs / 确认输入

Determine the analysis mode / 确定分析模式：

- **Live capture / 实时抓取**: capture a fresh bugreport from a connected device.
- **File analysis / 文件分析**: user provides a bugreport zip (`.zip`) or text file (`bugreport-*.txt`).
- **Screenshot analysis / 截图分析**: user provides a screenshot of battery graphs (Settings → Battery, or battery-historian HTML output).

Ask for / 询问：
- Bugreport file path OR confirmation to capture live. / Bugreport 文件路径或确认实时抓取。
- Specific concern (overall drain, specific app, wakelocks, network, GPS, alarms). / 具体关注点（整体耗电、特定应用、唤醒锁、网络、GPS、闹钟）。

### 2. Live capture (skip if user provides a file) / 实时抓取（如用户提供文件则跳过）

Run the capture script / 运行抓取脚本：

```bash
~/.claude/skills/battery-historian/scripts/capture-bugreport.sh \
  --output /tmp/bugreport-$(date +%Y%m%d-%H%M%S)
```

The script runs `adb bugreport`, waits for completion, and auto-extracts the zip. Typical capture takes 1–3 minutes.
脚本执行 `adb bugreport`，等待完成后自动解压。典型抓取耗时 1-3 分钟。

After capture / 抓取完成后：
- Verify the main `bugreport-*.txt` file exists and is non-empty. / 确认主 `bugreport-*.txt` 文件存在且非空。
- Note the output directory for subsequent steps. / 记录输出目录供后续步骤使用。

### 3. Extract key sections / 提取关键段落

From the bugreport txt file, extract the power-relevant sections. Consult `references/bugreport-parsing.md` for grep anchors and extraction commands.
从 bugreport 文本文件中提取功耗相关段落。参考 `references/bugreport-parsing.md` 获取 grep 锚点和提取命令。

Key sections to extract / 需提取的关键段落：

| Section / 段落 | Grep Anchor / 锚点 | Content / 内容 |
|---|---|---|
| Battery stats / 电池统计 | `DUMP OF SERVICE batterystats` | Per-UID power, wakelocks, alarms / 各 UID 功耗、唤醒锁、闹钟 |
| Power service / 电源服务 | `DUMP OF SERVICE power` | Wake lock list, suspend blockers / 唤醒锁列表、挂起阻塞 |
| Alarm manager / 闹钟管理 | `DUMP OF SERVICE alarm` | Scheduled alarms by package / 各包闹钟调度 |
| Battery service / 电池服务 | `DUMP OF SERVICE battery` | Current level, voltage, temperature / 当前电量、电压、温度 |
| App ops / 应用操作 | `DUMP OF SERVICE appops` | Per-app operation permissions / 各应用操作权限 |

Extract each section to a temp file for focused analysis / 将各段落提取到临时文件进行分析：
```bash
sed -n '/DUMP OF SERVICE batterystats/,/DUMP OF SERVICE/p' bugreport-*.txt > /tmp/batterystats.txt
```

### 4. Analyze batterystats / 分析 batterystats

Consult `references/batterystats-guide.md` for field-by-field interpretation. Focus on:
参考 `references/batterystats-guide.md` 获取逐字段解读。重点关注：

**Estimated power use (top consumers) / 预估功耗（耗电排行）：**
```
grep -A 100 "Estimated power use" /tmp/batterystats.txt | head -50
```

Look for apps with disproportionate power share. Flag any app using >20% of total power (excluding `idle`, `screen`, `phone`).
关注功耗占比异常的应用。排除 `idle`、`screen`、`phone` 后，任何应用占总功耗 >20% 应标记为异常。

**Wakelock analysis / 唤醒锁分析：**
```
grep -E "wake.*lock|partial|full" /tmp/batterystats.txt | sort -t: -k2 -n -r | head -20
```

Red flags / 异常指标：
- Partial wakelocks held >1 hour in a 24h period. / 24 小时内 partial wakelock 持锁超过 1 小时。
- More than 3 apps holding partial wakelocks simultaneously. / 同时有 3 个以上应用持有 partial wakelock。
- Wakelock duration exceeding screen-on time by >50%. / 唤醒锁时长超过亮屏时间 50% 以上。

**Alarm manager frequency / 闹钟频率：**
```
grep -E "alarm|Alarm" /tmp/batterystats.txt | grep -oP '\d+ running' | sort -n -r | head -10
```

Red flags / 异常指标：
- Alarms firing more than once per minute on average. / 闹钟平均每分钟触发超过 1 次。
- Exact-interval alarms (`setExact`, `setRepeating`) from non-system apps. / 非系统应用使用精确闹钟。

**Network drain / 网络耗电：**
```
grep -E "wifi|mobile|network|Mobile|Wifi" /tmp/batterystats.txt | grep -i "power\|drain\|mah"
```

### 5. Optional: Generate battery-historian HTML report / 可选：生成 battery-historian HTML 报告

If `battery-historian` (Google's Go tool) is installed / 如果已安装 `battery-historian`：

```bash
historian -a bugreport-*.txt
# Opens interactive HTML report at http://localhost:9999
# 在 http://localhost:9999 打开交互式 HTML 报告
```

If not installed, the raw text analysis above is sufficient. Note this in the report.
如未安装，上述文本分析已足够。在报告中注明即可。

### 6. Screenshot analysis (optional) / 截图分析（可选）

If the user provides a screenshot / 如果用户提供截图：

- **Battery graph (Settings → Battery) / 电池曲线图（设置→电池）**: Identify steep drop periods, correlate with time ranges. Report the time window and slope (e.g., "15% drop between 14:00–15:00 suggests heavy background activity"). / 识别电量骤降时段，关联时间范围。报告时间窗口和斜率。
- **Battery-historian HTML output / battery-historian 输出**: Parse the timeline bars for wakelocks, alarms, network activity. Identify clusters of activity. / 解析时间线上的唤醒锁、闹钟、网络活动条，识别密集活动区域。
- **App battery usage screen / 应用耗电界面**: Read the percentage breakdown, identify top consumers, cross-reference with wakelock data. / 读取百分比排行，识别耗电大户，与唤醒锁数据交叉验证。

Use the `Read` tool on the image to leverage vision capabilities for reading text and identifying patterns.
使用 `Read` 工具读取图片，利用视觉能力识别文字和模式。

### 7. Generate report / 生成报告

Structure the report as / 报告结构如下：

```
## 电池分析报告

**Bugreport**: <path>
**抓取时间**: <timestamp>
**电池电量**: <start>% → <end>%，持续 <duration>
**关注点**: <整体耗电 | 特定应用 | 唤醒锁 | ...>

### 总结
一段话诊断主要功耗问题。

### 耗电排行
| 排名 | 包名 / 组件 | 预估功耗 (mAh) | 占比 | 备注 |
|------|------------|---------------|------|------|
| 1    | ...        | ...           | ...  | ...  |

### 唤醒锁摘要
| 包名 | 唤醒锁名称 | 类型 | 时长 | 次数 |
|------|-----------|------|------|------|
| ...  | ...       | ...  | ...  | ...  |

### 闹钟频率
| 包名 | 闹钟类型 | 间隔 | 触发次数 | 备注 |
|------|---------|------|---------|------|
| ...  | ...     | ...  | ...     | ...  |

### 网络耗电
- Wifi: <X mAh>（占总功耗 <Y%>）
- 移动数据: <X mAh>（占总功耗 <Y%>）
- GPS: <X mAh>（占总功耗 <Y%>）

### 异常指标
1. <异常 + 证据>
2. <异常 + 证据>

### 优化建议
- <可执行的建议>
- <可执行的建议>
```

## Common Pitfalls / 常见陷阱

- **Bugreport is huge / Bugreport 文件巨大**: Full bugreport zips can be 50–200MB. Extract only the relevant sections rather than reading the entire file. / 完整 bugreport zip 可达 50-200MB，只提取相关段落。
- **batterystats reset / batterystats 已重置**: If `batterystats` was recently reset (`adb shell dumpsys batterystats --reset`), the data window is very short. Note the "Statistics since last charge" vs "Statistics since last reset" distinction. / 如果最近重置过，数据窗口很短。注意区分"上次充电以来"和"上次重置以来"。
- **mAh vs mW**: `Estimated power use` reports in mAh (capacity). This is an estimate based on voltage and current profiles, not a direct measurement. / 预估值基于电压电流曲线估算，非直接测量。
- **System apps / 系统应用**: `system_server`, `phone`, and `screen` are expected top consumers. Focus analysis on third-party and non-essential system apps. / 这些是预期的高耗电项，重点分析第三方和非必要系统应用。

## Additional Resources / 附加资源

### Reference Files / 参考文件
- **`references/bugreport-parsing.md`** — Bugreport structure, section anchors, extraction commands. / Bugreport 结构、段落锚点、提取命令。
- **`references/batterystats-guide.md`** — Field-by-field explanation of `dumpsys batterystats` output. / `dumpsys batterystats` 输出逐字段解读。

### Scripts / 脚本
- **`scripts/capture-bugreport.sh`** — ADB wrapper for live bugreport capture with auto-extraction. / ADB bugreport 抓取脚本，自动解压。
