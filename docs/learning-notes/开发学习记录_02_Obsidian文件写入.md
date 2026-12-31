# HealthObsidian 开发学习记录 02：Obsidian 文件写入

## 这一步做成了什么

第二个里程碑不再读取新的健康指标，而是单独打通“把文件写进 Obsidian 文件夹”这条链路。

现在 App 的流程是：

```text
用户点击“选择 Obsidian 文件夹”
        ↓
iPhone 弹出系统文件夹选择器
        ↓
用户选择 Vault 或其中的 Health 子文件夹
        ↓
App 先获得对该文件夹的临时访问权
        ↓
把访问权保存成 bookmark，下次打开 App 还能用
        ↓
用户点击“写入测试 Markdown”
        ↓
再次获得访问权，写入 HealthObsidian-Test.md
        ↓
界面显示已选文件夹、写入中、成功或具体错误
```

昨日步数读取功能仍然保留。测试文件里没有健康数据，也不会伪造步数。

## 修改了哪些文件

### 新增

1. `HealthObsidian/HealthObsidian/Export/VaultManager.swift`  
   负责文件夹选择结果、恢复权限、写入测试文件，以及把状态告诉界面。界面自己不直接操作文件系统。

2. `HealthObsidian/HealthObsidian/Export/VaultBookmarkStore.swift`  
   把文件夹的 bookmark 和显示名称存进 `UserDefaults`，下次启动再读出来。

3. `HealthObsidian/HealthObsidian/Export/SecurityScopedResource.swift`  
   专门处理 `startAccessingSecurityScopedResource` 和 `defer` 里的 `stopAccessingSecurityScopedResource`。

4. `HealthObsidian/HealthObsidian/Export/MarkdownFileWriter.swift`  
   用 UTF-8 原子写入 Markdown 文件。同名测试文件可以直接覆盖。

5. `HealthObsidian/HealthObsidian/Export/TestMarkdownDocument.swift`  
   生成测试文件内容：短 YAML frontmatter、生成时间、说明文字。

6. `HealthObsidian/HealthObsidian/Export/VaultError.swift`  
   把“没选文件夹、bookmark 失效、无法访问、写入失败”等错误翻译成中文。

7. `HealthObsidian/HealthObsidian/Utilities/ChineseDateFormatter.swift`  
   把日期显示成中文友好格式，例如 `2026年8月28日`，避免出现 `August 28, 2026 的累计步数` 这种中英混排。

8. `HealthObsidian/HealthObsidianTests/VaultExportTests.swift`  
   测试 Markdown 内容、日期格式、UserDefaults 存储、stale bookmark 刷新逻辑、原子覆盖写入，以及未选择文件夹时的错误。

### 修改

1. `HealthObsidian/HealthObsidian/ContentView.swift`  
   保留昨日步数卡片和按钮，新增文件夹状态、选择按钮、测试写入按钮，以及“同名测试文件会覆盖”的说明。

2. `HealthObsidian/HealthObsidian.xcodeproj/project.pbxproj`  
   把 `ENABLE_USER_SELECTED_FILES` 从 `readonly` 改成 `readwrite`，因为这个里程碑需要往用户选中的文件夹里写文件。

第一个里程碑的 HealthKit 代码没有回退。

## 几个重要的编程概念

### fileImporter

这是 SwiftUI 提供的系统文件夹/文件选择器。可以把它想象成 iPhone 自带的“文件”App 选目录窗口。

本项目这样用：

```swift
.fileImporter(
    isPresented: $isFolderImporterPresented,
    allowedContentTypes: [.folder],
    allowsMultipleSelection: false
) { result in
    vault.handlePickedFolder(result)
}
```

几个要点：

- `allowedContentTypes: [.folder]` 表示只选文件夹，不选单个 Markdown 文件。
- 用户点“取消”时，Apple 文档写明：`isPresented` 会变成 `false`，而且 **不会调用** `onCompletion`。所以取消不会清掉已经选好的文件夹，也不会当成错误。
- 选择成功后得到的不是普通路径字符串，而是带权限的 `URL`。

### URL

`URL` 在这里表示磁盘上的一个位置，例如：

```text
某个 Obsidian Vault
某个 Vault 下面的 Health 文件夹
Health 文件夹里的 HealthObsidian-Test.md
```

App 不能只记住“看起来像路径的文字”，因为 iOS 不允许 App 随便进出别的 App 的文件夹。真正能反复使用的是下面要讲的 bookmark。

### Security-scoped resource

iPhone 上每个 App 都有自己的沙盒。Obsidian 的 Vault 在沙盒外面，所以系统不会默认允许 HealthObsidian 读写它。

用户亲手选出文件夹后，系统会给 App 一张“临时通行证”。使用方法是：

```swift
let didStart = url.startAccessingSecurityScopedResource()
defer {
    if didStart {
        url.stopAccessingSecurityScopedResource()
    }
}
```

可以把它理解成：

```text
进门前刷卡
干活
出门时把卡还回去
```

`defer` 的意思是：无论后面成功还是失败，都会执行还卡这一步。如果不还，App 会泄漏系统资源，严重时以后再也无法访问用户选中的文件夹。

Apple 的 iOS 文档《Providing access to directories》和 SwiftUI `fileImporter` 文档都要求：先 `startAccessing`，才能读取、写入或创建 bookmark。

### Bookmark

临时通行证在 App 退出后会失效。如果希望下次打开 App 还能写同一个文件夹，就要把这张通行证变成 bookmark 保存下来。

bookmark 不是文件夹名字，而是一串系统生成的二进制数据。可以把它理解成：

```text
不是“我记得路怎么走”
而是“我保存了这扇门的钥匙”
```

iOS 和 macOS 这里不一样：

- macOS 沙盒常用 `.withSecurityScope`
- iOS 官方目录访问示例使用 `.minimalBookmark`

本项目按 iOS 官方示例创建 bookmark。如果系统告诉 App 这把钥匙已经过期（stale），App 会尝试用当前还能解析出的位置重新做一把新钥匙；做失败就请用户重新选择文件夹。

### UserDefaults

`UserDefaults` 是 iPhone 上很小的本地设置仓库，适合保存：

- bookmark 数据
- 文件夹显示名称，例如 `Health`

不适合保存大量健康数据。本项目也没有把健康数据写进 `UserDefaults`。

下次启动时，`VaultManager` 会先从这里恢复“上次选过哪个文件夹”，再尝试解析 bookmark。

### 原子写入

普通写文件如果写到一半断电或崩溃，可能留下一个半成品。原子写入的做法是：

```text
先写到旁边的临时文件
写完后再替换成正式文件
```

本项目使用：

```swift
try data.write(to: coordinatedURL, options: [.atomic])
```

测试文件允许覆盖同名 `HealthObsidian-Test.md`。界面和文件正文都会说明这一点。真正的每日健康文件以后会有单独策略；这一步只覆盖测试文件。

Apple 还建议对沙盒外的文件使用 `NSFileCoordinator`，避免和“文件”App、Obsidian、iCloud 同时读写时互相踩脚。写入时已经加上文件协调。

### 错误状态

界面会区分这些情况：

| 情况 | 用户会看到 |
| --- | --- |
| 还没选文件夹 | 尚未选择文件夹 |
| 用户取消选择器 | 保持原状，不报错 |
| 选择器没有返回目录 | 还没有选择 Obsidian 文件夹 |
| bookmark 无效 | 保存的文件夹权限无效，请重新选择 |
| bookmark 过期且无法刷新 | 文件夹位置已变化，请重新选择 |
| 无法获得访问权 | 无法获得该文件夹的访问权限，请重新选择 |
| 正在写入 | 正在写入 |
| 写入成功 | 写入成功，并显示文件名和中文时间 |
| 写入失败 | 显示系统返回的具体错误 |

测试文件如果已经存在，不算错误，会安全覆盖。

## 测试 Markdown 长什么样

文件名固定为：

```text
HealthObsidian-Test.md
```

内容大致是：

```markdown
---
title: HealthObsidian 写入测试
source: HealthObsidian
generated_at: 2026-08-28T17:30:00+08:00
kind: write-test
---

# HealthObsidian 写入测试

这份文件由 HealthObsidian 在本机生成，用来确认 App 能够把 Markdown 写入你选择的 Obsidian Vault 或其 Health 子文件夹。

生成时间：2026年8月28日 17:30

这不是健康数据导出，也不包含任何 Apple Health 指标。如果文件夹里已经有同名测试文件，本次写入会安全覆盖它。
```

## 我们如何验证

已经完成的自动验证：

- `git diff --check` 通过，没有空白字符问题。
- 使用 Xcode 对通用 iOS 设备构建，结果是 `BUILD SUCCEEDED`。
- 在 iPhone 17 Pro 模拟器上运行 `HealthObsidianTests`，结果是 `TEST SUCCEEDED`。
- 新增测试覆盖了：
  - 中文日期不含 `August`
  - YAML 时间是带时区的 ISO-8601
  - 测试 Markdown 含 frontmatter、生成时间和覆盖说明，且不含伪造步数
  - `UserDefaults` 能保存和清除 bookmark 设置
  - stale bookmark 会换成新数据；刷新失败会报错
  - 原子写入能创建文件，第二次写入会覆盖第一次
  - 未选择文件夹、空选择、选择失败都会给出明确中文错误

自动化测试无法代替真机点选真实 Obsidian 文件夹。模拟器里没有你 iPhone 上的 Obsidian Vault，系统目录选择器也无法在单元测试里自动点选。

## 你现在需要做的真机验收

1. 用数据线连接 iPhone 和 Mac，并在 iPhone 上信任此电脑。
2. 在 Xcode 顶部运行设备中选择你的 iPhone，不要选模拟器。
3. 确认 `Signing & Capabilities` 里 Team 仍是你的 `Personal Team`，并且能看到 `HealthKit`。
4. 按 `Command + R` 安装并运行。
5. 先点“连接 Apple Health”，确认昨日步数仍然能读，日期是 `2026年8月28日` 这种中文格式，而不是 `August 28, 2026`。
6. 点“选择 Obsidian 文件夹”。
7. 在系统选择器里找到 Obsidian Vault，或 Vault 下面的 `Health` 文件夹。
8. 选中文件夹后，界面应显示该文件夹名字。
9. 点“写入测试 Markdown”。
10. 界面应变为“正在写入”，然后显示“写入成功”。
11. 打开 Obsidian 或“文件”App，确认出现 `HealthObsidian-Test.md`。
12. 再点一次写入按钮，确认文件内容被更新，而不是报“文件已存在”。
13. 完全划掉 App 再打开，确认文件夹名字还在，不必重新选择就能再次写入。
14. 再打开一次选择器后点取消，确认已选文件夹不会被清掉。

如果 iPhone 要求开启开发者模式：

```text
设置 → 隐私与安全性 → 开发者模式
```

开启后需要重启。

如果以后权限被关掉，可以检查：

```text
设置 → 隐私与安全性 → 文件和文件夹
```

里面会列出 HealthObsidian。用户随时可以撤销访问，这时 App 必须提示重新选择文件夹。

## 可能看到的结果

### 成功写入

说明文件夹选择、bookmark 保存、security-scoped 访问和原子写入整条链路已经打通。

### 选择器里找不到 Obsidian

Obsidian iOS 通常把 Vault 放在 iCloud Drive 或“我的 iPhone”里。需要先在“文件”App 里能看到这个文件夹，HealthObsidian 才能选中它。

### 写入成功但 Obsidian 暂时看不到

iCloud 同步可能有几秒到几分钟延迟。可以先在“文件”App 里确认文件已经存在，再回到 Obsidian 下拉刷新。

### 显示权限无效或无法访问

可能原因：

- 上次选的文件夹被移动或删除。
- 系统里的文件访问权限被关掉。
- bookmark 已经 stale，而且无法自动刷新。

重新选择一次文件夹即可。

## 还没有做的功能

当前仍然没有：

- 距离、活动能量、锻炼时间
- 心率、HRV、VO₂ Max
- 睡眠分析
- 按天生成 `YYYY-MM-DD.md`
- Export Now 完整导出
- 后台自动刷新

下一个开发里程碑不应该继续堆健康指标，而应在确认这条写入链路稳定后，再把“读取健康数据”和“写入 Markdown”接起来。
