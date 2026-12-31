# HealthObsidian：受管笔记写入方案（v1）

## 目标

把当前“生成并覆盖 `yyyy-MM-dd.md`”升级为“写入 Obsidian Daily Note”：App 只更新自己拥有的健康数据区块，用户已有的日记、待办、属性和插件内容必须原样保留。同一日期反复写入应得到一个最新区块，不产生重复内容。

## 所有权与安全边界

正文使用稳定标记：

```markdown
<!-- health-obsidian:start version="1" id="daily-health" -->
...App 生成的正文...
<!-- health-obsidian:end id="daily-health" -->
```

Frontmatter 中只管理注释标记之间的键：

```yaml
---
# health-obsidian:start version=1
steps: 11243
sleep_hours: 7.3
# health-obsidian:end
---
```

规则：

1. 标记完整且唯一时，只替换标记内部，保留标记外每一个字符。
2. 文件不存在时，创建包含受管 YAML 和受管正文的新笔记。
3. 文件存在但没有标记时：在既有 frontmatter 末尾加入受管 YAML（没有 frontmatter 则在文件顶部新建），在正文末尾追加受管正文；绝不把既有内容当作旧模板删除。
4. 起止标记缺失、顺序错误或存在重复区块时，停止写入并给出可操作错误；不尝试“猜测修复”。
5. 旧版整篇健康日报没有受管标记，按普通用户内容处理，只追加新区块。此保守迁移可能暂时重复展示健康数据，但不会误删用户后来添加的文字。
6. 采用协调、原子化的 read-modify-write。解析或写入失败时，原文件保持不变。

## 路径与文件名

用户选择 Obsidian Vault（或希望作为根目录的文件夹），设置保存相对目录和文件名模板。

- 默认相对目录：`Daily/{yyyy}/{MM}`
- 默认文件名：`{yyyy}-{MM}-{dd}.md`
- 支持 token：`{yyyy}`、`{MM}`、`{dd}`
- UI 实时预览，例如 `Daily/2026/08/2026-08-31.md`
- 自动创建不存在的中间目录。
- 拒绝绝对路径、空路径段、`.`、`..`、斜杠形式的文件名以及解析后逃逸所选根目录的路径。
- 改动规则只影响后续写入，不移动、不删除旧文件。

所有日期 token 均使用生成该份日报的日历与时区，不能依赖设备语言导致数字变化。

## 可配置模型

新增版本化、`Codable`、存于本机 `UserDefaults` 的 `NoteWriteSettings`。解码失败回退默认值，但不要破坏已存原始数据。至少包含：

- `schemaVersion`
- `relativeDirectoryTemplate`
- `fileNameTemplate`
- `language`: 中文 / English
- `frontmatterEnabled`
- `bodyTemplate`
- 每项指标的 `enabled`、`yamlKey`、`unit`、`decimalPlaces`

指标 ID 使用代码内稳定枚举，不把显示名称当 ID。覆盖当前已有的活动、步态、心率、听力、睡眠、体重、身体感受和 warnings。时间戳及来源属于元数据，也要有稳定定义。

验证要求：

- YAML key 必须非空、唯一，并符合保守格式 `[A-Za-z_][A-Za-z0-9_-]*`。
- 小数位限制为 0...3。
- 单位只允许该指标支持的枚举值；v1 至少支持当前单位，距离支持 km/mi，体重支持 kg/lb，步长支持 cm/in，温度类以后再扩展。
- 禁用指标后，YAML 和正文均不输出该指标。
- 缺失数据输出空 YAML 值；正文按所选语言显示“无数据”/“No data”，不能伪造 0。

## 正文模板

采用受约束的 token 模板，不执行脚本、不支持任意表达式。v1 支持：

- `{{date}}`、`{{activity_date}}`、`{{generated_at}}`
- `{{activity}}`、`{{mobility}}`、`{{heart}}`、`{{hearing}}`、`{{sleep}}`、`{{body}}`、`{{check_in}}`、`{{warnings}}`

默认中英文模板由 App 提供；切换语言时只替换仍等于旧默认值的模板，避免覆盖用户自定义模板。未知 token、未闭合 token 或空模板不能保存。模板只渲染受管正文区块，不能触及区块外内容。

设置页提供：路径模板、文件名、语言、frontmatter 开关、指标开关与展开后的 YAML key/单位/小数位、正文模板编辑、恢复默认值，以及基于固定示例数据的路径和 Markdown 预览。

## 模块建议

- `NoteWriteSettings` / `NoteWriteSettingsStore`：配置及迁移。
- `DailyNotePathResolver`：日期 token 展开、路径验证和目录定位。
- `HealthMetricDefinition`：稳定指标 ID、取值、单位转换和格式化。
- `ManagedNoteRenderer`：生成受管 YAML 内容和正文内容。
- `ManagedNoteMerger`：纯字符串合并器，只负责标记与 frontmatter，不访问文件系统。
- `ManagedNoteWriter`：在 security-scoped 根目录中创建目录，协调并原子更新目标文件。
- `HealthExportManager`：读取健康数据后传给新写入管线，成功状态返回相对路径。
- `ExportSettingsView`：配置与预览。

保留现有测试 Markdown 写入功能。现有 `DailyHealthMarkdown` 可被拆分或作为兼容层，但正式日报不再调用整文件覆盖接口。

## 验收标准

自动测试至少覆盖：

1. 新文件创建。
2. 无标记的已有 Daily Note 被追加，原内容逐字保留。
3. 有标记文件只替换受管内容，日记、待办及其他 YAML 保留。
4. 同样输入连续写两次完全幂等，不出现第二个区块。
5. 缺失、倒置、嵌套或重复标记均拒绝写入且文件不变。
6. 已有/没有 frontmatter、空文件、无末尾换行、CRLF、中文与 emoji。
7. 路径 token、跨年/月、时区、目录创建及 traversal/绝对路径拒绝。
8. 指标开关、自定义且重复 YAML key、单位换算、小数位、缺失值和中英文。
9. 设置持久化、无效设置回退/报错及恢复默认。
10. 旧有 HealthKit、身体感受和 Vault bookmark 流程不回归。

构建与测试通过后在 iPhone 模拟器可见：导出页明确显示目标相对路径和“更新受管健康区块”的行为，不再宣称覆盖整篇文件。

