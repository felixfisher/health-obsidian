# Health → Obsidian iOS App 开发方案

## 1. 项目目标

开发一个极简 iOS App，用于将 Apple Health / Apple Watch 中的健康数据读取、按天聚合，并自动或手动导出为 Markdown 文件到用户指定的 Obsidian Vault 文件夹。

核心目标：

```text
Apple Watch / iPhone
        ↓
     HealthKit
        ↓
   iOS App 聚合
        ↓
    Markdown
        ↓
 Obsidian Vault
```

第一阶段优先做“稳定、准确、简单”，不追求完整复制 Health.md，不做复杂账号系统、云端服务器、支付、社交功能。

## 2. 产品定位

这是一个：

> Apple Health → Obsidian 的轻量级个人健康数据同步工具。

主要解决的问题：

1. Apple Health 数据难以长期结构化保存到个人知识库。
2. 快捷指令虽然免费，但复杂、容易出错、不方便维护。
3. 用户希望每天形成一个可被 Obsidian、Dataview、Claude Code、Codex、ChatGPT 读取的 Markdown 健康档案。
4. 后续可基于这些 Markdown 数据做长期健康趋势分析。

# 3. 第一阶段 MVP 范围

第一阶段只做以下功能。

## 3.1 HealthKit 授权

请求读取：

### Activity
- Steps
- Walking + Running Distance
- Active Energy Burned
- Apple Exercise Time

### Heart
- Resting Heart Rate
- Heart Rate Variability SDNN

### Fitness
- VO₂ Max

### Sleep
- Sleep Analysis
- Core
- Deep
- REM
- Awake
- Asleep Unspecified

# 4. 不做的功能

MVP 暂时不做：

- 用户登录
- 云端服务器
- 数据上传
- 社交功能
- 订阅
- 支付
- Apple Watch App
- Android
- 多设备同步
- 复杂图表
- AI 分析
- MCP
- CLI
- 实时健康监控
- 医疗建议
- 完整复制 Health.md
- 支持所有 Apple Health 指标

后续根据使用情况再扩展。

# 5. 开发技术栈

建议：

```text
Swift
SwiftUI
HealthKit
FileManager
UIDocumentPicker / fileImporter
Security Scoped Bookmark
BackgroundTasks
HKObserverQuery
```

最低架构：

```text
SwiftUI
+
HealthKit
+
本地文件系统
```

不需要后端。

# 6. 项目结构建议

```text
HealthObsidian/
├── App/
│   └── HealthObsidianApp.swift
├── Models/
│   ├── DailyHealth.swift
│   ├── SleepSummary.swift
│   └── ExportSettings.swift
├── Health/
│   ├── HealthKitManager.swift
│   ├── ActivityService.swift
│   ├── HeartService.swift
│   ├── FitnessService.swift
│   └── SleepService.swift
├── Export/
│   ├── MarkdownGenerator.swift
│   ├── VaultManager.swift
│   └── ExportService.swift
├── Background/
│   ├── HealthObserverManager.swift
│   └── BackgroundTaskManager.swift
├── Views/
│   ├── HomeView.swift
│   ├── HealthPermissionView.swift
│   ├── MetricsView.swift
│   ├── ExportSettingsView.swift
│   └── SettingsView.swift
└── Utilities/
    ├── DateHelper.swift
    └── UnitFormatter.swift
```

# 7. 核心数据模型

建议定义：

```swift
struct DailyHealth: Codable {
    var date: Date

    var steps: Double?
    var distanceKm: Double?
    var activeEnergyKcal: Double?
    var exerciseMinutes: Double?

    var restingHeartRate: Double?
    var hrvMs: Double?
    var vo2Max: Double?

    var sleep: SleepSummary?
}
```

睡眠：

```swift
struct SleepSummary: Codable {
    var sleepStart: Date?
    var sleepEnd: Date?

    var totalSleepSeconds: TimeInterval
    var deepSleepSeconds: TimeInterval
    var coreSleepSeconds: TimeInterval
    var remSleepSeconds: TimeInterval
    var awakeSeconds: TimeInterval
    var unspecifiedSleepSeconds: TimeInterval
}
```

# 8. HealthKit 权限

创建：

```swift
import HealthKit

let healthStore = HKHealthStore()
```

请求以下 read types：

```text
HKQuantityTypeIdentifier.stepCount
HKQuantityTypeIdentifier.distanceWalkingRunning
HKQuantityTypeIdentifier.activeEnergyBurned
HKQuantityTypeIdentifier.appleExerciseTime

HKQuantityTypeIdentifier.restingHeartRate
HKQuantityTypeIdentifier.heartRateVariabilitySDNN

HKQuantityTypeIdentifier.vo2Max

HKCategoryTypeIdentifier.sleepAnalysis
```

MVP 原则：

> App 只读取健康数据，不写入 HealthKit。

# 9. 日期规则

统一日期逻辑，避免跨午夜错误。

推荐：

## 健康日报日期 = 起床当天

例如：

```text
2026-08-29.md
```

其中：

### Activity
统计：
```text
2026-08-28 00:00
～
2026-08-29 00:00
```

即昨天全天。

### Sleep
统计：
```text
昨天晚上
～
今天早上
```

例如：
```text
2026-08-28 18:00
～
2026-08-29 12:00
```

实际应根据睡眠样本自动确定 sleepStart 和 sleepEnd。

最终：
```text
2026-08-29.md
=
8月28日全天活动
+
8月28日晚至8月29日早睡眠
```

# 10. Activity 数据统计

对于：

- Steps
- Walking + Running Distance
- Active Energy Burned
- Exercise Time

使用：

```text
HKStatisticsQuery
```

采用：

```text
cumulativeSum
```

因为这些属于累计型 quantity。

# 11. Heart 数据统计

## Resting Heart Rate

使用：
```text
discreteAverage
```

单位：
```text
count/min
```

输出：
```text
bpm
```

## HRV

HealthKit：
```text
heartRateVariabilitySDNN
```

单位：
```text
ms
```

第一版采用：
```text
当天平均值
```

后续可增加：
```text
median
last value
7-day baseline
```

# 12. VO₂ Max

HealthKit：
```text
vo2Max
```

VO₂ Max 不一定每天都有记录。

优先逻辑：
```text
查找昨天范围内最后一条记录
```

如果没有：
```text
查找最近有效 VO₂ Max
```

并标记真实测量日期：
```yaml
vo2_max: 46.2
vo2_max_measured_at: 2026-08-25
```

# 13. 睡眠处理

HealthKit Sleep Analysis 返回多个时间片：

```text
Awake
Core
Deep
REM
Asleep Unspecified
In Bed
```

## 13.1 禁止算法

不能：
```text
把所有 Sleep Analysis Samples 时长直接相加
```

因为 `In Bed` 可能与 Core / Deep / REM / Awake 重叠。

## 13.2 正确睡眠计算

总睡眠：
```text
Core
+
Deep
+
REM
+
Asleep Unspecified
```

不要把：
```text
Awake
In Bed
```

加入 total sleep。

分别统计：
```text
Deep
Core
REM
Awake
Unspecified
```

# 14. 睡眠数据源去重

用户可能同时使用：

```text
Apple Watch
AutoSleep
Oura
Pillow
Sleep Cycle
```

这些 App 可能同时向 HealthKit 写入睡眠。

MVP 建议：

## 方案 A：默认优先 Apple Watch
如果检测到 Apple Watch Sleep 数据：
```text
优先只使用 Apple Watch 来源
```

## 方案 B：允许用户选择睡眠数据源

设置页：
```text
Sleep Data Source

○ Apple Health Preferred
● Apple Watch
○ AutoSleep
○ Oura
○ Other
```

第一版至少提供 Apple Watch only 过滤能力。

# 15. Obsidian 写入方式

不需要 Obsidian API。

让用户第一次选择：
```text
Obsidian Vault / Health
```

文件夹。

使用：
```text
fileImporter
UIDocumentPickerViewController
```

获取目录 URL。

# 16. Security Scoped Bookmark

选择目录以后保存：
```text
Security Scoped Bookmark
```

下次启动恢复访问。

写入时：
```swift
url.startAccessingSecurityScopedResource()
```

写入完成后：
```swift
url.stopAccessingSecurityScopedResource()
```

必须正确处理 stale bookmark。

# 17. Markdown 文件格式

文件名：
```text
YYYY-MM-DD.md
```

例如：
```text
Health/2026-08-29.md
```

建议 Markdown：

```markdown
---
date: 2026-08-29
activity_date: 2026-08-28
steps: 11243
distance_km: 8.13
active_energy_kcal: 711
exercise_minutes: 57
resting_hr: 58
hrv_ms: 62
vo2_max: 46.2
vo2_max_measured_at: 2026-08-25
sleep_total_hours: 7.32
sleep_deep_hours: 0.91
sleep_core_hours: 4.38
sleep_rem_hours: 1.72
sleep_awake_hours: 0.31
sleep_start: 2026-08-28T00:31:00
sleep_end: 2026-08-29T08:08:00
source: Apple Health
---

# Health · 2026-08-29

## Activity · 2026-08-28

- Steps: 11,243
- Distance: 8.13 km
- Active Energy: 711 kcal
- Exercise: 57 min

## Heart

- Resting HR: 58 bpm
- HRV: 62 ms
- VO₂ Max: 46.2

## Sleep

- Sleep: 00:31 → 08:08
- Total: 7h 19m
- Deep: 55m
- Core: 4h 23m
- REM: 1h 43m
- Awake: 19m

---

Generated by Health → Obsidian
```

# 18. Markdown 设计原则

```text
YAML = 机器数据层
Markdown正文 = 人类阅读层
```

兼容：
```text
Obsidian Bases
Dataview
Claude Code
Codex
ChatGPT
```

# 19. App UI

首页：

```text
┌──────────────────────────┐
│     Health → Obsidian    │
│                          │
│ Apple Health      ✓      │
│ Obsidian Vault    ✓      │
│                          │
│ Last Export              │
│ 2026-08-29 08:31         │
│                          │
│      [ Export Now ]      │
└──────────────────────────┘
```

# 20. 设置页

## Metrics

```text
Activity
☑ Steps
☑ Distance
☑ Active Energy
☑ Exercise Minutes

Heart
☑ Resting Heart Rate
☑ HRV
☑ VO₂ Max

Sleep
☑ Total Sleep
☑ Deep
☑ Core
☑ REM
☑ Awake
```

# 21. Export Settings

```text
Obsidian Folder
[ Choose Folder ]

File Name
YYYY-MM-DD.md

☑ YAML Frontmatter
☑ Markdown Summary
☑ Overwrite Existing File
```

# 22. 手动同步

第一阶段必须优先保证：

```text
Export Now
```

稳定工作。

流程：
```text
用户打开 App
↓
点击 Export Now
↓
读取 HealthKit
↓
生成 DailyHealth
↓
生成 Markdown
↓
写入 Vault
↓
显示 Success
```

# 23. 自动同步

自动同步放到 MVP 后半阶段。

不要承诺：
```text
每天 08:00 精确执行
```

推荐：
```text
HKObserverQuery
+
enableBackgroundDelivery
```

逻辑：
```text
Apple Watch
↓
HealthKit 出现新数据
↓
Observer 收到更新
↓
系统允许后台唤醒
↓
重新生成当天 Markdown
```

# 24. Background Task

可辅助使用：
```text
BGAppRefreshTask
```

但只作为补充。

设计原则：
```text
HealthKit Background Delivery = 主要触发器
BGAppRefreshTask = 补充刷新机制
```

# 25. 文件覆盖策略

默认：
```text
Overwrite Existing File
```

当天健康数据变化时重新计算并覆盖同一天文件，最终每天只保留 1 个 Markdown。

# 26. 错误处理

必须处理：

- HealthKit 未授权
- Vault 未选择
- Bookmark 失效
- 无数据
- 写文件失败

无数据时不要伪造为 0。

例如：
```yaml
hrv_ms:
```

正文：
```text
HRV: No data
```

# 27. 隐私设计

原则：
```text
100% Local
```

MVP：
- 不上传服务器
- 不建立账号
- 不做 analytics
- 不做广告 SDK
- 不使用第三方健康云服务
- 不保存用户健康数据到开发者服务器

所有流程：
```text
HealthKit
↓
iPhone本地
↓
Obsidian用户自己的文件夹
```

# 28. 开发阶段成本策略

第一阶段不购买 Apple Developer Program。

使用：
```text
Free Apple Account
+
Xcode Personal Team
```

安装到自己的 iPhone 测试。

限制：
```text
Provisioning Profile 约 7 天有效
```

开发阶段每周重新 Build 即可。

# 29. 产品验证路径

```text
Phase 1
开发 MVP
$0

↓

Phase 2
自己连续使用 2～4 周
$0

↓

Phase 3
确认自己真的长期使用

↓

Phase 4
再决定是否加入 Apple Developer Program
$99/year
```

# 30. TestFlight 说明

TestFlight 不能绕过 Apple Developer Program。

```text
Apple Developer Program
$99/year
↓
App Store Connect
↓
TestFlight
```

可以不上架 App Store，只通过 TestFlight 邀请测试用户。

# 31. 商业化前验证路线

```text
v0.1 自己使用
↓
v0.2 修复 HealthKit / Sleep / Obsidian 问题
↓
连续自用 2～4 周
↓
确认稳定
↓
加入 Developer Program
↓
TestFlight
↓
5～20 个用户
↓
50～100 个 Obsidian / Apple Health 用户
↓
收集需求
↓
决定是否 App Store 上架
```

# 32. 第一阶段开发任务拆分

1. 建立 SwiftUI 项目。
2. 建立 HealthKitManager。
3. 实现 HealthKit Availability Check 和授权。
4. 实现 ActivityService。
5. 实现 HeartService。
6. 实现 FitnessService。
7. 实现 SleepService。
8. 建立 DailyHealth / SleepSummary Model。
9. 建立 MarkdownGenerator。
10. 建立 VaultManager。
11. 建立 ExportService。
12. 建立 HomeView。
13. 在真实 iPhone 上测试。

# 33. 第一版验收标准

必须满足：

## HealthKit
可读取：
```text
Steps
Distance
Active Energy
Exercise Minutes
Resting HR
HRV
VO₂ Max
Sleep
```

## Sleep
正确拆分：
```text
Deep
Core
REM
Awake
Total Sleep
```

且：
```text
Total Sleep ≠ 所有 Sleep Samples 简单相加
```

## Obsidian
用户可选择：
```text
Vault/Health
```

点击：
```text
Export Now
```

可创建：
```text
YYYY-MM-DD.md
```

## Markdown
必须包含：
```text
YAML Frontmatter
+
Readable Markdown
```

## Privacy
必须：
```text
100% Local
```

# 34. 第二阶段功能

MVP 稳定后再做：

```text
Workout
Body Weight
Blood Oxygen
Respiratory Rate
Heart Rate Recovery
Walking Heart Rate
Wrist Temperature
Body Fat
BMI
```

# 35. 第三阶段 Obsidian Dashboard

可支持：

```text
30-day HRV
Resting HR trend
Sleep duration
Deep sleep trend
REM trend
VO₂ Max
Steps
Training load
```

优先使用 Obsidian 插件，不在 App 内重复开发复杂图表。

# 36. 第四阶段 AI

长期架构：

```text
Apple Health
        ↓
HealthObsidian App
        ↓
Markdown
        ↓
Obsidian
        ↓
Claude Code / Codex
```

AI 可分析：

```text
过去30天HRV变化
睡眠时长与HRV关系
运动后的恢复时间
静息心率趋势
睡眠不足对第二天活动的影响
VO₂ Max长期趋势
```

# 37. AI 开发原则

1. 每次只完成一个模块。
2. 每个模块完成后先确保 Xcode Build 成功。
3. 不一次性生成整个 App。
4. HealthKit 数据处理必须优先保证正确性。
5. 睡眠算法必须写单元测试。
6. 所有 HealthKit 单位必须显式转换。
7. 所有日期必须使用 Calendar 处理，避免硬编码时区。
8. 不引入不必要的第三方 SDK。
9. 不添加后端。
10. 不添加账号系统。
11. 不添加网络请求。
12. 保持 100% Local First。

# 38. 推荐给 Codex / Claude Code 的第一条开发 Prompt

```text
你是一名资深 iOS / Swift / HealthKit 工程师。

我要开发一个名为 HealthObsidian 的 iOS App。

项目目标：

从 Apple Health / Apple Watch 读取健康数据，按天聚合，并将结果生成 Markdown 文件写入用户指定的 Obsidian Vault 文件夹。

技术要求：

- Swift
- SwiftUI
- HealthKit
- FileManager
- UIDocumentPicker / SwiftUI fileImporter
- Security Scoped Bookmark
- Local First
- 无服务器
- 无账号
- 无第三方 SDK

第一阶段先不要实现完整产品。

请先完成：

1. 创建项目基础目录结构；
2. 实现 HealthKitManager；
3. 检查 HealthKit 是否可用；
4. 请求读取以下 HealthKit 权限：
   - Steps
   - Walking + Running Distance
   - Active Energy
   - Apple Exercise Time
   - Resting Heart Rate
   - HRV SDNN
   - VO₂ Max
   - Sleep Analysis
5. 建立 DailyHealth 和 SleepSummary 数据模型；
6. 建立一个简单 SwiftUI HomeView；
7. HomeView 显示 HealthKit 授权状态；
8. 添加一个 Request Health Access 按钮。

暂时不要实现：
- Obsidian 导出
- 后台同步
- AI
- Charts
- Cloud
- Login
- Payment

要求：

- 使用现代 Swift Concurrency；
- 代码模块清晰；
- 避免 Massive View；
- 每个文件说明职责；
- 给出需要在 Xcode Signing & Capabilities 中开启的能力；
- 给出 Info.plist 所需 HealthKit Usage Description；
- 完成后先确保项目可以 Build；
- 不要继续下一阶段，等待我测试后再继续。
```

# 39. 项目核心原则

```text
Simple
Local
Private
Reliable
Obsidian-first
```

目标不是做一个 225+ 指标的 Health 平台，而是：

> 做一个最好用的 Apple Health → Obsidian 个人数据桥梁。

第一阶段成功标准：

```text
打开 App
↓
点击 Export
↓
Obsidian 出现一份准确、漂亮、结构化的健康 Markdown
```

完成以后，再讨论自动化、AI 和商业化。
