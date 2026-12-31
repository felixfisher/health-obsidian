# HealthObsidian 开发学习记录 06：借鉴 Athlytic 的健康数据分析

## 这一步做成了什么

此前 HealthObsidian 主要解决“采集原始健康数据并安全写进 Obsidian Daily Note”。这一阶段参考了 [Athlytic](https://athlyticapp.com/) 的核心设计理念，为 App 补齐了**基于个人动态基线的健康数据分析层**，同时一并完成了原开发方案遗留的 4 项核心 HealthKit 指标：

1. **补齐 HealthKit 关键生理指标**：新增读取 `Active Energy`（活动能量）、`Exercise Minutes`（锻炼时长）、`HRV (SDNN)`（心率变异性，优先取夜间睡眠窗）、`VO₂ Max`（最大摄氧量及测量日期）、`Respiratory Rate`（呼吸频率）和 `Blood Oxygen`（血氧饱和度）。
2. **引入 60 天个人滚动基线**：通过 `HKStatisticsCollectionQuery` 读取过去 60 天的个人 HRV、静息心率与活动能量基线，以及过去 7 晚的睡眠时长，不再拿“通用人群标准”评判个体状态。
3. **新增「健康分析」仪表盘 Tab**：在 App 内用原生 SwiftUI + Swift Charts 直观呈现 Recovery、Sleep、Exertion、Target Exertion Zone、Body Battery、Resting Stress、基线对比、近 7 天趋势图与生活方式影响分析。
4. **分析结果同步写入 Obsidian Daily Note**：新增 `{{analysis}}` 受管区块与 14 项分析类 YAML 字段，让 Obsidian Dataview / Bases 与 AI 也能直接基于结构化评分做长期回顾。

## 一、从 Athlytic 借鉴了哪些核心理念

Athlytic 的核心价值不在于堆砌更多原始数字，而是把 Apple Watch 的零散样本翻译成每天早上能指导行动的几个核心回答：

- **今天恢复得怎么样？（Recovery 0–100%）**：以夜间/当日 HRV 相对个人 60 天基线的偏离为主（权重 60%），结合静息心率 RHR 相对基线的变化（越低越好，权重 25%）和睡眠评分（15%），分为高恢复（67–100）、适中（34–66）和需休整（0–33）。若缺乏足够历史样本，冷启动阶段透明提示“基线校准中”；若缺少 HRV/RHR 核心自主神经信号，则返回空值，绝不伪造 0。
- **今天该练多猛？（Target Exertion Zone + Exertion 0–10）**：根据今日 Recovery 动态计算推荐负荷区间（例如 `6.6 – 8.6`）；前一日实际 Exertion 综合活动能量、锻炼时长、心率储备强度与步数，经渐进对数曲线映射到 `0.0–10.0`。
- **睡得够不够、修复好不好？（Sleep Score & 7-Day Sleep Debt）**：综合时长达成率（对照可自定义的每日睡眠目标，默认 7.5 小时）、修复性睡眠占比（`Deep + REM`）与睡眠效率，同时计算近 7 天滚动净睡眠债（允许补觉抵扣，下限为 0）。
- **身体电量与静息压力（Body Battery & Resting Stress）**：综合恢复度、睡眠补能、前日消耗与主观精力计算 0–100% 身体电量；基于 HRV 抑制与心率抬升估算静息心血管压力（低 / 适中 / 偏高 / 高）。
- **习惯到底有没有影响我？（Journal Impact Analysis）**：HealthObsidian 之前已经做了「身体感受」Tab（记录饮酒、咖啡杯数、不适、运动感受），这与 Athlytic 的 Journal 天然契合。通过将本机保存的每日分析快照与身体感受按日期关联，自动量化饮酒、高咖啡因（≥2 杯）、身体不适与优质运动对恢复度、睡眠评分和 HRV 的平均差值，且严格要求暴露组与对照组各至少有 2 天样本才输出方向结论，避免样本过少时误导。

## 二、代码模块与架构

所有分析计算严格保持 **100% 本地、纯函数、零第三方依赖、可独立单元测试**：

- `Models/HealthAnalysisModels.swift`：定义个人基线模型、恢复/压力枚举、目标负荷区间、双语结构化洞察 `AnalysisInsight`、历史快照 `DailyAnalysisSnapshot` 与生活方式影响模型。
- `Analytics/HealthAnalyticsEngine.swift`：纯函数健康分析引擎，包含 Recovery、Exertion、Target Zone、Sleep Score/Debt、Stress、Body Battery 与双语建议生成。
- `Analytics/HealthAnalysisHistoryStore.swift`：按日期保存最近 90 天分析快照与用户自定义每日睡眠目标（`UserDefaults` 本机存储）。
- `Analytics/LifestyleImpactAnalyzer.swift`：关联 `DailyCheckInStore` 与 `HealthAnalysisHistoryStore`，计算生活方式影响。
- `Analytics/HealthAnalysisManager.swift`：连接 HealthKit 读取、历史缓存与 UI 状态。
- `Health/HealthKitDailyReader.swift`：新增 6 项生理指标读取、60 天 `HKStatisticsCollectionQuery` 基线统计及一次查询聚合过去 7 晚睡眠时长。
- `Export/HealthMetricDefinition.swift` / `NoteWriteSettings.swift` / `ManagedNoteRenderer.swift`：接入新指标与 `{{analysis}}` 受管区块；`NoteWriteSettings` 升级至 `schemaVersion = 2`，旧版默认模板自动平滑升级包含 `{{analysis}}`，用户自定义模板原样保留。
- `Views/HealthAnalysisView.swift` & `ContentView.swift`：升级为 3 Tab 结构（健康分析 / 健康导出 / 身体感受），内置原生环形仪表盘、目标负荷刻度条、Swift Charts 7 日趋势图、生活方式影响卡片以及一键“示例预览”模式。

## 三、验证结果

在 Xcode 27.3 + iPhone 17 / iOS 26.5 模拟器上运行完整 `HealthObsidianTests`：

- 新增测试套件：`HealthAnalyticsEngineTests`、`LifestyleImpactAnalyzerTests`、`HealthAnalysisHistoryStoreTests`
- 扩展测试套件：`MetricNormalizerTests`、`ManagedNoteRendererTests`、`NoteWriteSettingsTests`、`HealthExportTests`
- 验证结果：**115 passed / 0 failed / 0 compiler warnings / 0 errors**

## 四、真机使用建议

1. 连接 iPhone 重新在 Xcode 中 Run 安装新版，首次点击「读取分析」或「更新受管健康区块」时，在系统弹窗中允许新增的 HRV、活动能量、锻炼时长、VO₂ Max、呼吸频率与血氧读取权限。
2. 如果你平时佩戴 Apple Watch 睡眠，60 天历史数据会在首次读取时立即生效，直接产出个性化基线评分；如果刚启用，系统会标注“基线校准中”并随着数据累积自动收敛。
3. 持续在「身体感受」页记录饮酒、咖啡、不适与运动感受，几天后即可在「健康分析」底部看到属于你自己的生活方式影响量化结果。
