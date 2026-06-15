# Android Bugreport Battery Analysis / 电池功耗分析

> English version below | 请见下方英文说明

---

## 📋 中文说明

### 简介

本项目是一个 **Claude Code 技能（Skill）**，专门用于分析 Android 设备的电池功耗行为。它能够从 Bugreport 文件中识别耗电大户、异常唤醒锁、异常闹钟调度、网络/GPS 异常耗电等问题。

支持三种工作模式：
- **实时抓取分析**：通过 ADB 直接从连接的设备抓取 Bugreport 并分析
- **文件分析**：分析已有的 Bugreport 文件（.zip 或 .txt）
- **截图分析**：分析用户提供的电池曲线图截图

### 功能特性

| 功能 | 说明 |
|---|---|
| 🔋 **电池基本状态** | 读取电压、温度、容量、健康度、充电状态 |
| 📊 **耗电排行** | 按 UID/应用统计预估耗电量（mAh）并排名 |
| 🔒 **Wakelock 分析** | 识别长时间持有唤醒锁的应用，统计持锁时长/次数 |
| ⏰ **闹钟调度** | 检测异常频繁的 Alarm Manager 唤醒 |
| 🌐 **网络耗电** | Wifi、移动数据、蓝牙、GPS 活跃时长统计 |
| 💤 **Doze 模式** | 分析深度休眠与空闲模式的表现 |
| 📈 **内核功耗** | Suspend 失败统计、IRQ 风暴、内核唤醒源分析 |

### 触发关键词

当用户在 Claude Code 中输入以下内容时，此技能将自动触发：

```
"analyze battery", "battery drain", "bugreport analysis", "power analysis", "wakelock analysis",
"分析电池", "电池耗电", "耗电分析", "bugreport分析", "功耗分析", "wakelock分析",
"唤醒锁", "电池统计", "电量分析", "耗电异常", "待机耗电", "后台耗电"
```

### 目录结构

```
bugreport-skill/
├── SKILL.md                    # 技能主定义文件
├── README.md                   # 本说明文档
├── scripts/
│   └── capture-bugreport.sh    # ADB Bugreport 自动抓取脚本
└── references/
    ├── bugreport-parsing.md    # Bugreport 解析指南
    └── batterystats-guide.md   # dumpsys batterystats 字段解读
```

### 使用方法

1. **安装技能**：将本目录链接到 Claude Code 的 skills 目录
   ```bash
   ln -s $(pwd) ~/.claude/skills/battery-historian
   ```

2. **调用分析**：在 Claude Code 中直接说：
   ```
   /battery-historian ~/Desktop/bugreport-xxx.txt
   或者中文：分析这个bugreport的功耗情况
   ```

3. **输出格式**：报告将包含以下章节：
   - 设备与电池总体状况
   - 放电构成（batterystats）
   - 核心问题分析
   - Wakelock 与可疑应用
   - CPU 与常驻进程
   - 连通性与信号
   - Doze 模式表现
   - 结论与优化建议（按优先级排序）

---

## 📋 English Documentation

### Introduction

This project is a **Claude Code Skill** dedicated to analyzing battery power consumption behavior on Android devices. It identifies power-hungry apps, excessive wakelocks, abnormal alarm scheduling, and network/GPS drain issues from Bugreport files.

Three operating modes supported:
- **Live Capture Analysis**: Capture and analyze Bugreport directly from connected device via ADB
- **File Analysis**: Analyze existing Bugreport files (.zip or .txt)
- **Screenshot Analysis**: Analyze battery graph screenshots provided by the user

### Features

| Feature | Description |
|---|---|
| 🔋 **Basic Battery Status** | Read voltage, temperature, capacity, health, charging state |
| 📊 **Power Ranking** | Estimate power consumption (mAh) per UID/app and rank |
| 🔒 **Wakelock Analysis** | Identify apps holding wakelocks for extended periods, count duration/frequency |
| ⏰ **Alarm Scheduling** | Detect abnormally frequent Alarm Manager wakeups |
| 🌐 **Network Drain** | Wifi, mobile data, Bluetooth, GPS active time statistics |
| 💤 **Doze Mode** | Analyze deep sleep and idle mode performance |
| 📈 **Kernel Power** | Suspend failure statistics, IRQ storms, kernel wakeup source analysis |

### Trigger Keywords

This skill automatically activates when the user types the following in Claude Code:

```
"analyze battery", "battery drain", "bugreport analysis", "power analysis", "wakelock analysis",
"battery stats", "battery historian", "power consumption", "battery usage", "wake lock", "alarm manager"
```

### Directory Structure

```
bugreport-skill/
├── SKILL.md                    # Main skill definition file
├── README.md                   # This documentation
├── scripts/
│   └── capture-bugreport.sh    # ADB Bugreport auto-capture script
└── references/
    ├── bugreport-parsing.md    # Bugreport parsing guide
    └── batterystats-guide.md   # dumpsys batterystats field reference
```

### Usage

1. **Install the skill**: Link this directory to Claude Code's skills folder
   ```bash
   ln -s $(pwd) ~/.claude/skills/battery-historian
   ```

2. **Invoke analysis**: In Claude Code, simply say:
   ```
   /battery-historian ~/Desktop/bugreport-xxx.txt
   ```

3. **Output format**: The report includes these sections:
   - Device and battery overview
   - Power breakdown (batterystats)
   - Core issue analysis
   - Wakelock and suspicious apps
   - CPU and persistent processes
   - Connectivity and signal
   - Doze mode performance
   - Conclusion and prioritized optimization recommendations

---

## 🔍 Analysis Methods / 分析方法

### Chinese / 中文

本技能使用 **分段并行分析** 策略处理大型 Bugreport 文件（通常 50-200 MB）：
1. 文件按行数均分为 4 段
2. 4 个并行 Agent 同时分析各段
3. 汇总所有发现，输出结构化诊断报告

### English

This skill uses a **segmented parallel analysis** strategy for large Bugreport files (typically 50-200 MB):
1. File is evenly split into 4 segments by line count
2. 4 parallel Agents analyze each segment simultaneously
3. All findings are aggregated into a structured diagnostic report

---

## 📄 License / 许可证

This skill is designed for Claude Code environment. For Android battery analysis.
