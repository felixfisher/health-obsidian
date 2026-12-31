# HealthObsidian 开发学习记录 01：读取昨日步数

## 这一步做成了什么

我们把 Xcode 创建的默认 `Hello, world!` App，改造成了第一个可验证的 HealthObsidian 版本。

现在 App 的流程是：

```text
用户点击“连接 Apple Health”
        ↓
iPhone 显示健康数据权限页
        ↓
App 请求只读取步数
        ↓
计算昨日 00:00 至今日 00:00
        ↓
查询这段时间内的累计步数
        ↓
在页面上显示结果、无数据或错误
```

这还不是完整的 Health → Obsidian App。它的作用是先证明最关键的 Apple Health 读取链路能够工作。

## 修改了哪些文件

### 1. `HealthObsidian/HealthObsidian/Health/HealthKitManager.swift`

这是 Apple Health 功能的管理器。

可以把它想象成一位“健康数据专员”，界面不需要知道 HealthKit 的复杂细节，只需要让它：

1. 请求步数读取权限。
2. 查询某个时间段内的步数，并如实说明已知的边界限制。
3. 把当前状态告诉界面。

它包含的状态有：

- `idle`：还没有开始。
- `requestingAuthorization`：正在请求权限。
- `loading`：正在查询数据。
- `loaded`：成功获得步数。
- `noData`：没有读到数据。
- `unavailable`：设备不支持 Apple Health。
- `failed`：发生错误。

这种写法叫做“状态驱动 UI”：界面根据状态自动变化，而不是到处手动修改文字和按钮。

### 2. `HealthObsidian/HealthObsidian/Utilities/HealthDateRange.swift`

这个小工具专门计算“昨日”的开始和结束时间。

例如当前时间是 2026 年 8 月 29 日上午 9:30，它会返回：

```text
开始：2026-08-28 00:00
结束：2026-08-29 00:00
```

不能简单地用“当前时间减去 24 小时”，因为时区和夏令时可能使某个自然日不是刚好 24 小时。使用 `Calendar` 是更正确的方式。

### 3. `HealthObsidian/HealthObsidian/ContentView.swift`

这是 SwiftUI 界面。我们把默认地球图标替换为了：

- App 标题和健康图标。
- 当前连接/读取状态卡片。
- “连接 Apple Health”按钮。
- 加载中的进度提示。
- 本地隐私说明。

`@StateObject` 表示界面会持有一个 `HealthKitManager`，并在它的状态变化时自动刷新。

### 4. `HealthObsidian/HealthObsidian/HealthObsidian.entitlements`

Entitlement 可以理解为 App 申请的“系统通行证”。

仅在 Swift 代码中写 `import HealthKit` 还不够。App 必须在签名配置中声明自己需要 HealthKit 能力，iOS 才会允许它请求健康权限。

当前只添加了 HealthKit 基础能力，没有申请写入健康数据。

### 5. `HealthObsidian/HealthObsidian.xcodeproj/project.pbxproj`

这是 Xcode 的工程配置文件。我们在里面完成了：

- 关联 HealthKit entitlement。
- 添加健康数据读取用途说明。
- 标记 HealthKit Capability 已开启。
- 把原来的多平台目标收窄为 iOS/iPadOS，避免运行设备中混入 macOS 和 visionOS。

用途说明是 iPhone 在弹出授权页时告诉用户“为什么要读取健康数据”的文字。没有它，App 请求 HealthKit 时可能直接退出。

### 6. `HealthObsidian/HealthObsidianTests/HealthObsidianTests.swift`

这里加入了第一个自动化测试。

测试会故意构造一个上海时区的日期，然后检查程序计算出的范围是否真的是 8 月 28 日 00:00 到 8 月 29 日 00:00。

自动测试的意义是：以后修改日期代码时，如果不小心破坏了规则，测试会立即报错。

## 几个重要的编程概念

### SwiftUI

SwiftUI 是 Apple 的界面框架。在传统工具中，可能需要用鼠标拖拽控件；在 SwiftUI 中，界面主要由 Swift 代码描述。

例如：

```swift
Text("连接 Apple Health")
Button("开始") { }
```

因此可以在 VS Code 中编辑界面，再回到 Xcode 预览、编译和运行。

### HealthKit

HealthKit 是 Apple 提供的健康数据框架。App 不能随便读取健康数据，必须同时满足：

1. Xcode 工程开启 HealthKit Capability。
2. App 包含隐私用途说明。
3. 用户在 iPhone 上主动允许。

本版本向 `requestAuthorization` 传入的写入类型为空集合，读取类型只有 `stepCount`，所以它是只读的。

### 异步任务

系统授权和健康数据查询不会瞬间完成。`async` / `await` 表示程序可以等待这些操作，同时不把界面卡住。

```swift
await healthKit.connectAndLoadYesterdaySteps()
```

可以理解为：“等健康管理器完成授权和查询，期间允许 App 继续响应界面。”

### HealthKit 的隐私特性

一个容易误解的地方是：

> HealthKit 不会向 App 明确透露用户是否拒绝了读取权限。

`requestAuthorization` 成功只代表授权请求流程已经完成，不代表用户一定点击了“允许”。

所以我们的界面不会武断地显示“已授权”。查询不到数据时，会显示：

```text
没有数据，或未允许读取权限。
```

这是为了遵守 Apple 的隐私设计。

## 复核后修正的边界问题

在完成第一版代码后，我们又做了一次“对抗性复核”。它的目标不是证明代码写得好，而是专门寻找可能出错的地方。

本次修正了：

1. **跨午夜样本**：查询同时严格限制样本的开始和结束时间，避免把今天凌晨的步数计入昨日。
2. **授权期间跨日**：先完成用户授权，然后再重新计算“昨日”，避免用户在午夜前点击、午夜后完成授权时读错日期。
3. **重复点击**：已经在授权或查询时，新的请求会直接返回，避免多个结果互相覆盖。
4. **异常数值**：在把 HealthKit 的小数转成整数前，先检查数值是否有限、非负且未超过整数范围，避免异常数据导致 App 崩溃。

### 一个需要知道的 HealthKit 边界取舍

HealthKit 的一条步数样本可能代表一小段时间内的总步数。如果某条样本恰好从昨日 23:59 跨到今日 00:01，HealthKit 并没有告诉我们每一分钟分别走了几步，所以 App 无法完全精确地拆分这条数据。

当前的 MVP 选择是：

> 排除跨越日期边界的整条样本，优先保证不把今天的步数计入昨日。

这可能使午夜附近的极少量步数被忽略。这是已知取舍，需要在真机试用期间将结果与 Apple “健康”App 对比，再决定是否改用其他统计策略。

## 我们如何验证

已经完成的自动验证包括：

- 用 Xcode 26.6 执行通用 iOS 构建。
- Swift 和 HealthKit 代码编译成功。
- 在 iPhone 17 Pro 模拟器上运行本地日期边界、夏令时和异常数值转换测试。
- 检查生成的 `Info.plist`，确认包含健康数据读取用途说明。
- 检查 Xcode 最终构建设置，确认引用 HealthKit entitlement。

自动化构建为了验证代码，关闭了真机签名。因此还必须在你的 iPhone 上完成最后验收。

## 你现在需要做的真机验收

1. 用数据线连接 iPhone 和 Mac，并在 iPhone 上选择信任此电脑。
2. 在 Xcode 顶部运行设备中选择你的 iPhone，不要选模拟器。
3. 在左侧选中蓝色的 `HealthObsidian` 工程图标。
4. 选择 App Target，打开 `Signing & Capabilities`。
5. 确认 Team 是你自己的 `Personal Team`，并且能看到 `HealthKit`。
6. 按 `Command + R` 安装并运行。
7. 点击“连接 Apple Health”。
8. 在系统页面允许读取步数。
9. 把 App 显示的昨日步数与 iPhone “健康”App 中的数字对比。

如果 iPhone 要求开启开发者模式，前往：

```text
设置 → 隐私与安全性 → 开发者模式
```

开启后 iPhone 会要求重启。

## 可能看到的结果

### 成功显示步数

说明签名、HealthKit 权限、日期范围和步数查询的整条链路已经打通。

### 显示“未读取到步数”

可能原因：

- 昨日确实没有步数数据。
- 授权页中没有允许读取步数。
- 之前曾拒绝权限。

可以前往 iPhone 的“设置/健康”权限页检查 HealthObsidian 的权限。

### 签名或 Capability 报错

先在 Xcode 的 `Signing & Capabilities` 中检查：

- `Automatically manage signing` 已勾选。
- Team 已选择。
- Bundle Identifier 是唯一的。
- Capability 列表中包含 HealthKit。

## 还没有做的功能

当前只读取昨日步数，还没有：

- 距离、活动能量和锻炼时间。
- 心率、HRV 和 VO₂ Max。
- 睡眠分析。
- Obsidian 文件夹选择。
- Markdown 生成和写入。
- 后台自动刷新。

下一个开发里程碑应该是：

> 让用户选择一个 Obsidian 文件夹，并成功写入一份测试 Markdown 文件。
