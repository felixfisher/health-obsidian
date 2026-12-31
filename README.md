<p align="center">
  <img src="docs/assets/app-icon.png" alt="HealthObsidian App Icon" width="120" />
</p>

<h1 align="center">HealthObsidian</h1>

<p align="center">
  100% 本地运行的轻量级 iOS App，将 Apple Health / Apple Watch 每日健康数据与主观身体感受安全写入 Obsidian Daily Note。
</p>

---

## 核心特性

- **Apple Health 每日聚合**：按日报日期读取并聚合前一日全天活动（步数、步行与跑步距离）、步态、心率、听力、睡眠（多阶段去重统计，排除 `In Bed` 重复累加）及体重等数据；无数据时保持为空，绝不伪造 `0`。
- **每日身体感受（Body Check-in）**：内置独立 Tab 记录精力、心情、不适、饮酒、咖啡、运动感受与当日备注，仅存储在 iPhone 本机 `UserDefaults`，随当日健康数据一并导出，不写回 HealthKit。
- **安全写入 Obsidian Daily Note（受管区块）**：
  - 通过稳定标记（`<!-- health-obsidian:start ... -->` 与 `# health-obsidian:start ...`）仅更新 App 拥有的健康 YAML 和 Markdown 区块。
  - 完整保留用户的日记、待办、标签及其他 frontmatter，同日重复导出保持幂等。
  - 标记损坏/重复、路径越界或符号链接逃逸时 **fail closed**，拒绝写入且原文件不变；使用 `NSFileCoordinator` 协调原子写入。
- **灵活配置与实时预览**：
  - 自定义相对目录与文件名模板（默认 `Daily/{yyyy}/{MM}/{yyyy}-{MM}-{dd}.md`）。
  - 支持中文 / English 模板、YAML frontmatter 开关、单指标开关/YAML 字段名/单位/小数位与受约束正文模板。
- **100% Local & 隐私优先**：无账号、无后端、无云端同步、无第三方分析或广告 SDK。

## 数据流与日期规则

```text
Apple Watch / iPhone (HealthKit) + 每日身体感受 (Local UserDefaults)
                                ↓
                         HealthObsidian App
                                ↓
              受管 YAML / Markdown 区块合并与原子写入
                                ↓
            Obsidian Vault / Daily/{yyyy}/{MM}/{yyyy}-{MM}-{dd}.md
```

- **活动数据**：统计所选日报日期的前一个自然日全天。
- **睡眠数据**：统计前一晚至所选日报当天中午的睡眠窗口，并按阶段去重。
- **身体感受**：归属所选日报日期本身。

## 项目结构

```text
.
├── HealthObsidian/                      # Xcode 工程与源码
│   ├── HealthObsidian.xcodeproj
│   ├── HealthObsidian/
│   │   ├── CheckIn/                     # 每日身体感受本地存储
│   │   ├── Export/                      # 受管笔记渲染、合并、路径解析与安全写入
│   │   ├── Health/                      # HealthKit 读取与睡眠聚合
│   │   ├── Models/                      # DailyHealth / DailyCheckIn 数据模型
│   │   ├── Utilities/                   # 日期范围与数值归一化
│   │   └── Views/                       # 健康导出、身体感受与导出设置界面
│   ├── HealthObsidianTests/             # 单元测试（103 passed）
│   └── HealthObsidianUITests/
└── docs/
    ├── assets/app-icon.png              # App 图标原图
    ├── Health_to_Obsidian_iOS_App_开发方案.md
    ├── managed-note-writing-spec.md     # 受管笔记写入规范（v1）
    ├── progress.md                      # 当前进度快照
    ├── memory/                          # 开发阶段日志
    └── learning-notes/                  # 开发学习记录 01–05
```

## 快速开始

1. 使用 Xcode 打开 [`HealthObsidian/HealthObsidian.xcodeproj`](HealthObsidian/HealthObsidian.xcodeproj)。
2. 在 **Signing & Capabilities** 中：
   - 将 **Team** 切换为你自己的 Apple ID（免费 `Personal Team` 即可用于个人真机测试）。
   - 如需修改包名，调整 **Bundle Identifier**。
   - 确认已启用 **HealthKit** Capability。
3. 连接 iPhone（需在系统设置中开启“开发者模式”），按 `Command + R` 编译安装。
4. 在 App 中授权 HealthKit 读取，并选择你的 Obsidian Vault 目录（通过 Security-Scoped Bookmark 持久化访问权限）。

> 提示：使用免费 Apple Personal Team 签名时，真机安装证书有效期为 7 天，到期后在 Xcode 重新 Run 即可续签。

### 运行单元测试

在 Xcode 中选择 iOS Simulator，按 `Command + U` 运行 `HealthObsidianTests`。

## 当前状态与路线图

- [x] HealthKit 多指标读取与睡眠分阶段聚合
- [x] Obsidian Vault 选择与 Security-Scoped Bookmark 持久化
- [x] 每日主观身体感受记录与按日期合并导出
- [x] 受管 YAML / Markdown 区块合并与 fail-closed 安全写入
- [x] 路径/文件名模板、指标配置、中英文正文模板与预览
- [x] 103 项单元测试覆盖核心合并、路径校验与数据归一化逻辑
- [ ] 补齐原方案中剩余 4 项 HealthKit 指标：`Active Energy`、`Exercise Minutes`、`HRV (SDNN)`、`VO₂ Max`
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

## License

[MIT](LICENSE)
