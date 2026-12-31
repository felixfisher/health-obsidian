<p align="center">
  <img src="docs/assets/app-icon.png" alt="HealthObsidian App Icon" width="120" />
</p>

<h1 align="center">HealthObsidian</h1>

<p align="center">
  100% 本地运行的轻量级 iOS App，参考 Athlytic 理念提供基于个人滚动基线的健康数据分析，并将 Apple Health / Apple Watch 数据、分析洞察与每日主观身体感受安全写入 Obsidian Daily Note。
</p>

---

## 核心特性

- **Athlytic 风格健康数据分析仪表盘（内置「健康分析」Tab）**：
  - **60 天个人滚动基线**：自动从 Apple Health 统计过去 60 天个人 HRV、静息心率与活动能量基线，基于个人体质而非人群均值评分；冷启动期自动透明提示“基线校准中”。
  - **恢复度 Recovery（0–100%）与目标负荷区间（Target Exertion Zone）**：综合夜间/当日 HRV 与静息心率相对个人基线的偏离及睡眠质量，每日给出清晰恢复分级（高恢复 / 适中 / 需休整）与推荐负荷区间。
  - **运动负荷 Exertion（0.0–10.0）**：结合活动能量、锻炼时长、心率储备强度与步数，通过渐进负荷曲线量化前一日心血管压力。
  - **睡眠深度分析与 7 日睡眠债（Sleep Debt）**：计算睡眠综合评分（0–100%）、睡眠效率、修复性睡眠占比（Deep + REM）及近 7 日滚动净睡眠债，并支持自定义每日睡眠目标（默认 7.5 小时）。
  - **身体电量（Body Battery）与静息压力（Resting Stress）**：综合恢复度、睡眠补能、前日消耗与自主神经偏离给出 0–100 电量与压力分级。
  - **近 7 天趋势图（Swift Charts）**：按日沉淀本机快照，直观查看恢复度、睡眠评分与运动负荷 7 日趋势。
  - **生活方式影响分析（Journal Impact Analysis）**：结合「身体感受」Tab 记录的饮酒、咖啡（≥2 杯）、身体不适与运动状态，量化各项习惯对个人恢复度、睡眠评分与 HRV 的真实影响。
- **完整的 Apple Health 每日指标聚合**：覆盖步数、步行+跑步距离、活动能量（Active Energy）、锻炼时长（Exercise Minutes）、静息能量、爬楼、步态、心率、静息心率、HRV（SDNN）、VO₂ Max（含测量日期）、呼吸频率、血氧饱和度、耳机音量、分阶段去重睡眠与体重；无数据时留空，绝不伪造 `0`。
- **每日身体感受（Body Check-in）**：独立 Tab 记录精力、心情、不适、饮酒、咖啡、运动感受与当日备注，仅存储在 iPhone 本机 `UserDefaults`，随当日健康数据一并导出，不写回 HealthKit。
- **安全写入 Obsidian Daily Note（受管区块）**：
  - 通过稳定标记（`<!-- health-obsidian:start ... -->` 与 `# health-obsidian:start ...`）仅更新 App 拥有的健康 YAML 和 Markdown 区块（含新增 `{{analysis}}` 分析区块）。
  - 完整保留用户的日记、待办、标签及其他 frontmatter，同日重复导出保持幂等；标记损坏、路径越界或符号链接逃逸时 **fail closed**，采用 `NSFileCoordinator` 协调原子写入。
- **灵活配置与实时预览**：自定义相对目录与文件名模板（默认 `Daily/{yyyy}/{MM}/{yyyy}-{MM}-{dd}.md`）、中英文模板、YAML frontmatter 开关、单指标开关/YAML 字段名/单位/小数位与预览。
- **100% Local & 隐私优先**：无账号、无后端、无云端同步、无第三方 SDK。

## 数据流与日期规则

```text
Apple Watch / iPhone (HealthKit + 60 天个人基线) + 每日身体感受 (Local UserDefaults)
                                ↓
             HealthAnalyticsEngine & LifestyleImpactAnalyzer
                  ↓                                      ↓
        App 内「健康分析」仪表盘              受管 YAML / Markdown 区块原子写入
                                                         ↓
                                  Obsidian Vault / Daily/{yyyy}/{MM}/{yyyy}-{MM}-{dd}.md
```

- **活动数据**：统计所选日报日期的前一个自然日全天。
- **睡眠数据**：统计前一晚至所选日报当天中午的睡眠窗口，并按阶段去重。
- **HRV / 呼吸 / 血氧**：优先读取睡眠窗口均值（更贴近清晨静息恢复状态），若无则回退至活动自然日。
- **身体感受**：归属所选日报日期本身，并参与本机生活方式影响分析。

## 项目结构

```text
.
├── HealthObsidian/                      # Xcode 工程与源码
│   ├── HealthObsidian.xcodeproj
│   ├── HealthObsidian/
│   │   ├── Analytics/                   # Athlytic 风格健康分析引擎、历史趋势缓存与生活方式影响分析
│   │   ├── CheckIn/                     # 每日身体感受本地存储
│   │   ├── Export/                      # 受管笔记渲染、合并、路径解析与安全写入
│   │   ├── Health/                      # HealthKit 多指标与 60 天基线读取、睡眠去重聚合
│   │   ├── Models/                      # DailyHealth / DailyCheckIn / HealthAnalysisModels
│   │   ├── Utilities/                   # 日期范围与数值归一化
│   │   └── Views/                       # 健康分析仪表盘、健康导出、身体感受与导出设置界面
│   ├── HealthObsidianTests/             # 单元测试（115 passed, 0 warnings）
│   └── HealthObsidianUITests/
└── docs/
    ├── assets/app-icon.png              # App 图标原图
    ├── Health_to_Obsidian_iOS_App_开发方案.md
    ├── managed-note-writing-spec.md     # 受管笔记写入规范（v1）
    ├── progress.md                      # 当前进度快照
    ├── memory/                          # 开发阶段日志
    └── learning-notes/                  # 开发学习记录 01–06
```

## 快速开始

1. 使用 Xcode 打开 [`HealthObsidian/HealthObsidian.xcodeproj`](HealthObsidian/HealthObsidian.xcodeproj)。
2. 在 **Signing & Capabilities** 中：
   - 将 **Team** 切换为你自己的 Apple ID（免费 `Personal Team` 即可用于个人真机测试）。
   - 如需修改包名，调整 **Bundle Identifier**。
   - 确认已启用 **HealthKit** Capability。
3. 连接 iPhone（需在系统设置中开启“开发者模式”），按 `Command + R` 编译安装。
4. 在「健康分析」Tab 点击 **读取分析**（或点击右上角 **示例预览** 先行体验界面），在「健康导出」Tab 选择 Obsidian Vault 目录并更新受管健康区块。

> 提示：使用免费 Apple Personal Team 签名时，真机安装证书有效期为 7 天，到期后在 Xcode 重新 Run 即可续签。

### 运行单元测试

在 Xcode 中选择 iOS Simulator，按 `Command + U` 运行 `HealthObsidianTests`（当前 115 项单元测试全部通过，0 警告）。

## 当前状态与路线图

- [x] HealthKit 完整核心指标读取（含 Active Energy、Exercise Minutes、HRV、VO₂ Max、呼吸频率、血氧与分阶段睡眠去重）
- [x] 60 天个人滚动基线与 7 日滚动净睡眠债计算
- [x] Athlytic 风格健康分析仪表盘（Recovery、Exertion、Target Exertion Zone、Sleep Score、Body Battery、Resting Stress、7 日趋势图与生活方式影响分析）
- [x] Obsidian Vault 选择、Security-Scoped Bookmark 与受管 YAML / Markdown 区块原子写入（含 `{{analysis}}` 分析区块）
- [x] 每日主观身体感受记录、导出设置与中英文实时预览
- [x] 115 项单元测试覆盖分析引擎、影响分析、受管合并、路径安全与数据归一化
- [ ] 后台自动同步（`HKObserverQuery` + `enableBackgroundDelivery` / `BGAppRefreshTask`）

## 文档索引

- [开发方案](docs/Health_to_Obsidian_iOS_App_开发方案.md)
- [受管笔记写入规范（v1）](docs/managed-note-writing-spec.md)
- [当前进度快照](docs/progress.md)
- 开发学习记录：
  - [01 - HealthKit 昨日步数](docs/learning-notes/开发学习记录_01_HealthKit昨日步数.md)
  - [02 - Obsidian 文件写入](docs/learning-notes/开发学习记录_02_Obsidian文件写入.md)
  - [03 - 正式导出](docs/learning-notes/开发学习记录_03_正式导出.md)
  - [04 - 多指标与睡眠](docs/learning-notes/开发学习记录_04_多指标与睡眠.md)
  - [05 - 身体感受与受管日报写入](docs/learning-notes/开发学习记录_05_身体感受与受管日报写入.md)
  - [06 - Athlytic 风格健康数据分析](docs/learning-notes/开发学习记录_06_Athlytic风格健康数据分析.md)

## License

[MIT](LICENSE)
