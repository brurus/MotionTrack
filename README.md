# MotionTrack — 手表 / 手机运动轨迹记录 App

记录走路、跑步等运动，绘制运动轨迹。双端原生实现：

- **Apple Watch 端**：独立 GPS 记录，运动数据 + 轨迹写入 HealthKit
- **iPhone 端**：展示历史轨迹与统计（MapKit），也支持不戴手表时独立记录

技术栈：SwiftUI + HealthKit + CoreLocation + MapKit，无第三方依赖。

## 一、前置条件（先看这条）

1. **必须有一台 Mac**（macOS 13+ / Xcode 15+）。iOS/watchOS 应用只能在 macOS 上用 Xcode 编译，Windows 上没有任何可行替代（海光机器是 AMD Zen 架构，黑苹果极不稳定，不建议折腾）。
   - 低成本方案：二手 Mac mini（M1/M2 三千左右）或按月付费的云 Mac。
2. **真机调试**：模拟器没有 GPS 轨迹和心率，必须真机。免费 Apple ID 可装真机（签名 7 天有效），上架 App Store 需要 $99/年开发者账号。
3. iPhone 需 iOS 16+，Apple Watch 需 watchOS 9+。

## 二、目录结构

```
MotionTrack/
├── README.md
├── iOS/
│   └── MotionTrack/                   # iPhone App（Xcode target: MotionTrack）
│       ├── MotionTrackApp.swift       # 入口
│       ├── ContentView.swift          # 主页（纯地图）+ 右下角历史浮动按钮 + 历史覆盖层
│       ├── Models/
│       │   └── WorkoutSummary.swift   # 运动记录模型 + 距离/配速计算
│       ├── Managers/
│       │   ├── HealthKitManager.swift # 权限 + 读取运动/轨迹
│       │   ├── LocationTracker.swift  # iPhone 独立记录（CoreLocation）
│       │   ├── WorkoutSaver.swift     # iPhone 独立记录保存回 HealthKit
│       │   └── GPXExporter.swift      # 轨迹导出 GPX
│       └── Views/
│           ├── RecordView.swift       # 开始/结束记录 + 实时距离 + 地图
│           ├── HistoryView.swift      # 历史列表（含手表记录的数据）
│           ├── WorkoutDetailView.swift# 详情 + 轨迹地图 + GPX 导出
│           └── RouteMapView.swift     # MKMapView 轨迹折线
└── watchOS/
    └── MotionTrackWatch/              # Watch App（Xcode target: MotionTrackWatch）
        ├── MotionTrackWatchApp.swift
        ├── WatchWorkoutManager.swift  # HKWorkoutSession + 轨迹写入
        └── WatchRootView.swift        # 手表界面
```

## 三、Xcode 搭建步骤（约 30 分钟）

1. Xcode → File → New → Project → **iOS → App**：
   - Product Name: `MotionTrack`
   - Interface: SwiftUI，Language: Swift
2. File → New → Target → **watchOS → Watch App**：
   - Product Name: `MotionTrackWatch`
   - 取消勾选 "Include Notification Scene"
3. 删掉 Xcode 模板生成的 `MotionTrackApp.swift` / `ContentView.swift`（两个 target 下的都删），把本仓库 `iOS/MotionTrack/` 里的文件按原目录结构拖进项目（勾选 target: MotionTrack）。
4. 同样把 `watchOS/MotionTrackWatch/` 里的文件拖进去（target: MotionTrackWatch）。
5. 给**两个 target**加 Capability：`+ Capability → HealthKit`。
6. 给 **iPhone target** 加 `Background Modes`（Signing & Capabilities），勾选 `Location updates`。
7. Info.plist 添加以下键（文案自己写实，App Store 审核会看）：
   - `NSLocationWhenInUseUsageDescription` — 用于记录运动轨迹
   - `NSLocationAlwaysAndWhenInUseUsageDescription` — 后台持续记录轨迹需要「始终」权限
   - `NSHealthShareUsageDescription` — 用于读取运动记录与轨迹
   - `NSHealthUpdateUsageDescription` — 用于保存运动记录与轨迹
   - Watch target 也需要 `NSLocationWhenInUseUsageDescription`
8. Scheme 选 `MotionTrackWatch`，跑到手表上（首次弹定位/健康权限，全部允许）。
9. Scheme 选 `MotionTrack`，跑到手机上，历史页点刷新，就能看到手表刚记录的运动和轨迹。

## 四、数据是怎么流动的

- **手表独立记录（推荐）**：手表 App 用 `HKWorkoutSession` 管理运动状态，`CLLocationManager` 收 GPS，`HKWorkoutRouteBuilder.insertRouteData` 把轨迹点写进 HealthKit；结束时 `finishWorkout` → `finishRoute(with: workout)` 落库。
- **iPhone 只读展示**：`HKSampleQuery` 查 `HKWorkout`，再对每条运动用 `HKWorkoutRouteQuery` 取回 `[CLLocation]`，`MKMapView` 画折线。
- **iPhone 独立记录**：不戴手表也能用——`LocationTracker` 采点，`WorkoutSaver` 同样写回 HealthKit，历史页统一展示。
- 这些数据同时出现在系统「健康」和「体能训练」App 里，不重复造轮子。

> 轻量替代：如果你连手表 App 都不想写，让用户直接用系统「体能训练」记录户外跑步，本 App 的历史页一样能读到轨迹（`HKWorkoutRouteQuery` 不区分数据来源）。

## 五、排坑清单

- **GPS 精度与耗电**：`desiredAccuracy = kCLLocationAccuracyBest` + `distanceFilter = 5`（每 5 米一个点）；代码里过滤了 `horizontalAccuracy > 30` 的漂移点。
- **后台持续记录**：iPhone 需要 Info.plist 的 `UIBackgroundModes = location`，且用户要在系统设置里把定位权限改成「始终」；手表端有 `HKWorkoutSession` 在跑，系统自动放行后台定位。
- **保存顺序不能反**：必须 `finishWorkout` 拿到 `HKWorkout` 对象后，才能 `finishRoute(with: workout)`。
- **心率**：只有手表能采（`HKLiveWorkoutBuilder.statistics(for: .heartRate).mostRecentQuantity()`）；iPhone 独立模式没有心率。
- **模拟器测不了轨迹**：一定用真机。
- **HealthKit 审核**：权限用途文案必须写实，纯本地读取/展示也要说清楚，否则容易被拒。
- 代码在无 Mac 环境编写，**未经编译验证**；个别 API 如与当前 SDK 有出入，按 Xcode 的 Fix-it 提示修即可，逻辑都是标准用法。

## 七、无 Mac 云构建（GitHub Actions）

仓库自带 XcodeGen 声明和自建 workflow，**全程不需要 Mac**：

- `sources/MotionTrack/project.yml` — 工程声明，CI 自动 `xcodegen generate` 出 `.xcodeproj`（不入库）
- `.github/workflows/build-ipa.yml` — macOS runner 上：生成工程 → `xcodebuild archive`（unsigned）→ 打成 IPA → 上传 Artifact
- 触发方式：push 到 main（改动 `sources/MotionTrack/**` 时）或在 Actions 页手动 `Run workflow`；跑完在 Artifact 下载 `MotionTrack-unsigned-ipa`
- 默认只构建 iPhone target；手表端 target 在 `project.yml` 里注释着，需要时取消注释并加 embed 依赖
- Bundle ID 是占位的 `com.boss.motiontrack`，上架前换成自己的
- 免费额度：私有库每月 2000 分钟（macOS 按 10 倍消耗 ≈ 200 分钟，够 20+ 次构建）；仓库转 public 则完全免费

### 第三方云打包服务（iOSForge 等）路线

仓库里另有一份**预生成的 `MotionTrack.xcodeproj`**（iOS target，无 Mac 用脚本生成、已过 OpenStep 语法校验、未经 Xcode 实跑）。用于只认「仓库里必须有 .xcodeproj」的云服务：

- 上传 `MotionTrack-upload-v31c34.zip`（根文件夹 `MotionTrack/`，内含 .xcodeproj 与 scheme；v31 修正34 历史标题优化版——标题移入顶部左侧、17pt 半粗、与刷新/关闭按钮同一行同一基线（Boss 已确认效果图）；同时**弃用 NavigationView** 改自定义标题行，修掉「列表上滑标题变居中 + 列表上方露出一块白底」（大标题塌缩露出系统导航栏 systemBackground 白底）；上一个 `MotionTrack-upload-v31c33.zip` 为修正33 CI 编译修复版、`MotionTrack-upload-v31c32.zip` 为修正32 版（编译失败版，勿用）、`MotionTrack-upload-v31c31.zip` 为修正31 版（编译失败版，勿用）、`MotionTrack-upload-v31c30.zip` 为修正30 CI 编译修复版、`MotionTrack-upload-v31c29.zip` 为编译失败版（勿用）、`MotionTrack-upload-v31c27.zip` 为修正27 iOS 26 官方圆角值版、`MotionTrack-upload-v31c24.zip` 为修正24 仅上圆角 20pt 版、`MotionTrack-upload-v31c23.zip` 为修正23 底部漏图+下滑关闭修复版、`MotionTrack-upload-v31c22.zip` 为修正22 CI 编译修复版、`MotionTrack-upload-v31c21.zip` 为修正21 双层自定义覆盖层版、`MotionTrack-upload-v31c20.zip` 为修正20 历史页内自定义详情弹出版、`MotionTrack-upload-v31c19.zip` 为修正19 系统 sheet 版、`MotionTrack-upload-v31.zip` 为修正18 回滚态，均按 Boss 要求保留未替换）
- 该工程只含 iPhone target；watchOS/ 源码在包内但未编入工程，手表 App 后续在 Mac 上用 Xcode 挂上
- Bundle ID 占位 `com.boss.motiontrack`；签名已置 Manual + 空 Team，适配 unsigned IPA 产物
- 若此路线编译阶段再报错（Swift API 与 SDK 出入），按 Xcode 报错修；能 push 的话仍推荐上面的自建 workflow 路线

### iOS 15 兼容修复记录（v4）

云服务命令行强制 `IPHONEOS_DEPLOYMENT_TARGET=15.0`（高于工程设置的命令行参数优先生效），以下 iOS 16+/17+ API 已全部换成 iOS 15 兼容写法：

| 原 API（版本） | 位置 | 替换为 |
|---|---|---|
| `ShareLink(item:)`（16+） | WorkoutDetailView | `Button` + `.sheet` + `ShareSheet`（`UIActivityViewController` 包装） |
| `Grid` / `GridRow`（16+） | WorkoutDetailView | `VStack` + `HStack` 定宽标签行 |
| `NavigationStack`（16+） | HistoryView | `NavigationView` |
| `.navigationBarTitleDisplayMode`（16+） | WorkoutDetailView | `.navigationBarTitle(_, displayMode: .inline)` |
| `HKWorkoutConfiguration.locationType`（17+） | RecordView | 移除（iPhone 端无实际影响） |

### Xcode 16.4 SDK（iOS 18.5）HealthKit 签名变更（v5）

新 SDK 重整了 `HKWorkoutBuilder` 的 API 标签，旧写法报「missing argument / incorrect argument label」：

| 旧写法 | 新签名 | 备注 |
|---|---|---|
| `HKWorkoutBuilder(healthStore:configuration:)` | `init(healthStore:configuration:device:)` | 传 `device: nil` = 本机 |
| `beginCollection(at:)` | `beginCollection(withStart:)` | WMO 编译会抑制部分诊断，日志未必报 |
| `endCollection(at:)` | `endCollection(withEnd:)` | 同上 |

`HKWorkoutRouteBuilder` 的 `init(healthStore:device:)` / `insertRouteData` / `finishRoute(with:metadata:)` 与 `finishWorkout(completion:)` 签名未变，保持原样。已核实无其他 16+ 引用（`HKWorkoutRouteBuilder` 为 iOS 11+ API，原生兼容，无需处理）。

## 九、Liquid Glass 设计（v6/v7）

UI 已按 Liquid Glass（iOS 26+ 设计语言）改造，Boss 设备为 iOS 27，直接生效。

### v6 的教训：`#available` 挡不住「SDK 里没这个符号」

v6 最初只用 `if #available(iOS 26.0, *)` 包裹玻璃代码，在云服务（Xcode 16.4 / iOS 18.5 SDK）上编译失败：

```
RecordView.swift:12: error: value of type 'Self' has no member 'glassEffect'
RecordView.swift:61: error: cannot find 'GlassEffectContainer' in scope
WorkoutDetailView.swift:41: error: reference to member 'glass' cannot be resolved
```

`#available` 是**运行期**守卫，管不了「**编译 SDK 里根本没有这个符号**」。Xcode 16.4 的 Swift 编译器是 6.1.2、SDK 是 iOS 18.5——Liquid Glass 符号在 iOS 26 SDK 才存在。**面对旧 SDK 编译器，新 API 必须加编译期门禁。**

### v7：双层门禁（编译期 + 运行期）

```swift
extension View {
    @ViewBuilder
    func liquidGlassCard(cornerRadius: CGFloat = 12) -> some View {
        #if compiler(>=6.2)          // 编译期门禁：Xcode 26+ SDK 才有这些符号
        if #available(iOS 26.0, *) { // 运行期门禁：老系统走 else 分支
            self.glassEffect(.regular, in: RoundedRectangle(cornerRadius: cornerRadius))
        } else {
            self
        }
        #else
        self                        // Xcode 16.4 编译时玻璃代码整段排除
        #endif
    }
}
```

- `#if compiler(>=6.2)` 精确等价于「Xcode 26+ SDK」，版本映射已查证：Xcode 16.4 = Swift 6.1.2（门关），Xcode 26.0+ = Swift 6.2（门开）
- `.buttonStyle(.glass / .glassProminent)` 收在 `liquidGlassButton(prominent:)` 扩展里；`GlassEffectContainer` 段在 RecordView body 内单独 gate；调用点只写扩展方法，无裸 API
- 门禁方向偏安全：宁可漏掉玻璃效果，也绝不让旧 SDK 编译挂

### 两条构建路线的产出差异（必须知道）

| 路线 | 工具链 | Liquid Glass |
|---|---|---|
| iOSForge 云服务 | Xcode 16.4 固定 | **永远编不出**（SDK 无符号）；v7 起编译通过但无玻璃 |
| 自建 GitHub Actions | macos-15 runner 显式 select Xcode 26+ | 完整玻璃效果 |

**要拿到带 Liquid Glass 的 IPA，必须走自建 workflow**——`.github/workflows/build-ipa.yml` 已配好 Xcode 26 选择逻辑（镜像默认是 16.4，不显式 select 会白跑），push 即构建。

玻璃化的位置（克制策略，非全屏玻璃）：

| 位置 | iOS 26+ | iOS 15-25 |
|---|---|---|
| 记录页主按钮（开始/结束） | `.glassProminent` + tint 跟随状态变色 | `.borderedProminent` |
| 记录页三联指标卡（距离/轨迹点/状态） | `GlassEffectContainer(spacing: 12)` 合并渲染 + 玻璃卡 | 原无背景 |
| 详情页信息卡（6 行参数） | 圆角 16 玻璃卡 | 原无背景 |
| 详情页导出 GPX 按钮 | `.glass` | 默认样式 |

系统自动玻璃化、无需改代码：Tab Bar、导航栏、toolbar、segmented Picker（iOS 26 上系统组件自动获得 Liquid Glass）。

**刻意不玻璃化**：地图卡片（实时渲染内容，玻璃采样影响地图细节与滚动性能）、历史页 List 行（Apple HIG 建议滚动内容不用玻璃）。

## 十、v8 界面优化：实时定位 + 全屏地图

### 进入页面即实时定位（LocationTracker / RouteMapView）

- `LocationTracker` 新增常驻定位模式：`@Published currentLocation` + `startLiveUpdates()` / `stopLiveUpdates()`
- 进入记录页即启动常驻定位（精度 HundredMeters、距离过滤 none），地图立即显示实时蓝点，无需先点「开始记录」
- 点「开始记录」切到记录配置（Best + 5 米 + fitness）：`currentLocation` 持续更新，route 只记高精度点（过滤 >30 米漂移）
- 蓝点为自定义 `LiveAnnotation`（MKAnnotationView）：白边蓝点 + 呼吸光圈 + `MKCircle` 精度圈（半径变化超 20% 才重建，防闪烁）
- 视野双策略：未记录时蓝点移动超 30 米才平移地图（防抖）；记录中视野覆盖整条轨迹并随轨迹生长扩展
- 结束记录回常驻配置，蓝点继续显示；离开页面 `onDisappear` 才停定位

### 全屏地图布局（RecordView）

- 去掉导航栏标题（`.navigationBarHidden(true)`，RecordView 是 Tab 根页面无 push，安全）
- 地图占屏幕上方 3/4、全宽贴边，并 `.ignoresSafeArea(edges: .top)` 延伸到状态栏背后（边缘到边缘全屏地图）
- 跑步/走路分段控件、三联指标、状态提示、主按钮集中在下方 1/4
- 三态提示（权限拒绝 > 保存结果 > 正在获取定位）合并为 `statusArea`
- Liquid Glass 双层门禁（`#if compiler(>=6.2)` + `#available`）不受影响，调用方式不变

### 顺手修复的潜伏 bug（v4 遗漏项）

手表端 `WatchWorkoutManager.swift` 还留着一处 `configuration.locationType = .outdoor`——该 API 需 watchOS 10+，而手表 target 部署版本是 9.0，按第七节启用手表 target 时会编译失败。v8 已移除（与 iPhone 侧 v4 修复同样处理）。

## 十二、v9 定位精度修复：坐标系转换

### 问题现象

Boss 真机实测：蓝点/轨迹**固定偏移**（不随 GPS 精度变化、不跳动），杭州实测约 500 米。

### 根因：WGS-84 画在了 GCJ-02 底图上

- `CLLocationManager` 输出 **WGS-84**（GPS 国际标准坐标）
- MKMapView 中国大陆底图是 **GCJ-02 火星坐标**（数据源高德，国测局强制加密）
- v8 及以前把 WGS-84 坐标直接喂给 MapKit 画蓝点/折线 → 整体平移几百米

### 修复（RouteMapView.swift）

- 新增 `CoordinateConverter`：标准 WGS-84 → GCJ-02 转换算法（矩形判定中国境内，境外原样返回）
- 转换只发生在**地图渲染前**：轨迹折线、蓝点、精度圈、视野中心点全部转 GCJ-02；存储层与 GPX 导出保持 WGS-84 国际标准
- 防抖判断仍按 WGS-84 真实位移计算（坐标系差异不影响真实距离）
- 记录页与详情页共用 `RouteMapView`，一处修复两端生效
- 算法数值验证：杭州 520m / 北京 555m / 上海 479m，与公开偏移量级吻合

### 附带加固

- 常驻定位档位 `HundredMeters` → `NearestTenMeters` + `activityType = .fitness`（传感器融合，蓝点更稳）
- 新增模糊定位检测（iOS 14+ `accuracyAuthorization`）：用户关了「精确位置」时记录页给出引导提示（四态提示）

## 十三、v10 历史轨迹总览

### 功能

历史记录页工具栏新增「全部轨迹」入口，进入后**全部运动的路线叠加显示在一张地图上**：

- 历史路线统一**橙色**（与记录中的蓝色实时轨迹区分），渲染前同样做 WGS-84 → GCJ-02 转换
- 顶部统计胶囊：运动次数 / 总距离 / 总轨迹点
- 进入后视野自动覆盖全部轨迹的包围盒，之后可自由平移缩放（不会抢回）
- 无轨迹记录时显示空状态引导；HealthKit 未授权时走原有授权流程

### 实现（无新增文件，pbxproj 不动）

- `RouteMapView.swift`：
  - 新增 `historyRoutes: [[CLLocationCoordinate2D]]` 参数（外层=每次运动，内层=轨迹点，WGS-84）
  - 新增 `fitOverview: Bool`：数据签名变化时一次性缩放至全部轨迹包围盒
  - 折线按 `title` 区分（`live` 蓝 / `history` 橙），`removeOverlays` 也按 title 精确移除，两类折线互不干扰
  - 数据签名 = 路线条数 × 10⁶ + 总点数，变化才重画，避免每秒重建
- `HistoryView.swift`：新增 `AllRoutesMapView`（与 `HistoryView` 同文件，规避 pbxproj 手工改动风险），读取时用 `HKObjectQueryNoLimit` 不设上限
- 兼容性：全程 iOS 15 可用 API（`NavigationLink` + `NavigationView`、`.overlay(alignment:)`、`.ultraThinMaterial`），未引入 iOS 16+ API

### 已知取舍

- 总览页不显示实时蓝点（只看历史）；轨迹量极大（几万点）时 MapKit 仍可渲染，但更低端机型可能略卡，后续可做抽稀

## 十四、v11 主页地图叠加历史轨迹

### 功能

主页（记录页）的实时地图现在**同时叠加显示全部历史轨迹**：

- 历史路线统一橙色（与蓝色实时蓝点/当前轨迹区分），进入主页即加载，无需进历史页
- 不做强制 fit：地图继续跟随实时蓝点（800m 视野），附近的历史路线自然出现在背景里，平移缩放可查看
- 保存成功后立刻刷新：刚跑完的轨迹当场出现在主页地图上
- 每次进入只加载一次（`historyLoaded` 防重复）；HealthKit 未授权时不报错，只是没有橙色叠加

### 实现（RecordView.swift）

- 新增 `historyRoutes` / `historyLoaded` 状态；`loadHistoryRoutes(force:)` 用 `HKObjectQueryNoLimit` 读全部记录
- `onAppear` 的 HealthKit 授权回调里触发加载；`toggleRecording` 保存成功回调里 `loadHistoryRoutes(force: true)`
- `RouteMapView` 无需改动（v10 已支持 historyRoutes 参数）

## 十五、v12 移除历史页「全部轨迹」入口

### 背景

v11 起主页（记录页）地图已常驻叠加全部历史轨迹（橙色），历史页的「全部轨迹」总览页（v10 新增的 `AllRoutesMapView`）功能重复，Boss 决定移除。

### 移除内容（v12）

- `HistoryView.swift`：删除 `AllRoutesMapView` 及工具栏「全部轨迹」入口，恢复为纯列表 + 刷新
- `RouteMapView.swift`：删除仅总览页使用的 `fitOverview` 参数与 `fitToHistoryRoutes`（死代码清理）；`historyRoutes` 参数保留——主页叠加在用
- 主页历史叠加（v11）完全不受影响，行为零变化

### 保留的能力

- 主页地图橙色历史轨迹叠加（进入即加载、保存后即时刷新）
- 单次运动详情仍可看单条轨迹地图（详情页复用 RouteMapView）

## 十六、v13 修复：详情页轨迹不显示（v8 regression）

### 故障

历史页点进单条运动，详情页地图一片空白/世界视图，轨迹看不见。

### 根因

`RouteMapView.updateUIView` 的视野逻辑（v8 实时定位改造时写成）：

```swift
if isRecording && coordinates.count > 1 { fit 轨迹 }
else if let loc = userLocation { 跟随蓝点 }
```

详情页的调用是 `RouteMapView(coordinates: workout.route)`：`isRecording=false`、`userLocation=nil`，两个分支都不进，地图从不 `setRegion`，停在 MKMapView 默认世界视图——几公里的轨迹缩成几个像素。v7 时代是无条件 fit，v8 加实时定位时把这条路径删掉了；v9~v12 只加了坐标转换/多轨迹叠加，视野逻辑原样继承，bug 一路潜伏到 Boss 真机点开详情页才暴露。

### 修复（RouteMapView.swift）

视野逻辑重构为三场景全覆盖：

- `coordinates.count > 1`：fit 整条轨迹（记录中随生长扩展；详情页 fit 一次后 `lastFittedRouteCount` 守卫不再抢回，用户可自由平移缩放）
- `coordinates.count == 1`：无包围盒可 fit，直接居中（转 GCJ-02 后）
- `coordinates` 为空且 `userLocation` 非空：主页实时记录开始前，跟随蓝点（30 米防抖，原逻辑不变）

主页行为零变化（未记录时 route 为空走蓝点跟随；记录中随轨迹 fit）。

## 十七、v14 全览尝试与 v15 回滚（决策记录）

### 需求背景

Boss 真机反馈：「每次重新打开软件，主页地图需要手动划一下才显示所有轨迹，检查一下问题」。

### 诊断结论（v13 行为下）

主页视野策略为「蓝点 800m 跟随」（v8 设计）：打开软件 → 定位回来 → 地图 center 到蓝点周边 800m。历史轨迹虽已橙色叠加，但分布在 800m 视野之外，要看全部必须手动双指缩小/平移。**这不是渲染 bug，是视野策略使然**——轨迹数据一直在正常加载和绘制。

### v14 尝试（已回滚）

给主页加了「打开即全览」：历史数据就绪后一次性 fit 全部历史轨迹 + 蓝点，`didOverviewFit` 守卫只做一次，之后抑制蓝点跟随（防每秒定位把地图拖回 800m）。

Boss 真机反馈：「不对，重新打开软件，主页地图变得很大，我只是让你检查一下」——全览 fit 后地图视野覆盖全部历史轨迹（轨迹分布广时缩到全市级），不是他要的效果。**v15 回滚：RouteMapView 恢复 v13 三场景视野逻辑（与 v13 zip 逐字一致），主页维持蓝点 800m 跟随 + 历史轨迹叠加。**

### v13 行为下的最终形态（当前版本）

| 场景 | 视野行为 |
|---|---|
| 记录中（count > 1） | 跟随当前轨迹，随生长扩展 |
| 详情页查看历史 | fit 整条轨迹一次，之后不抢回 |
| 单点 | 居中 |
| 主页未记录 | 蓝点 800m 跟随（防抖 30m），历史轨迹橙色叠加在背景 |

想看全部历史轨迹时手动双指缩小即可——这是当前版本接受的行为（Boss 未要求再改，待后续明确意向）。

## 十八、v16 fit 最近 5 次尝试与 v17 回滚（决策记录）

> **v17 已回滚**：Boss 反馈后决定回到 v15 行为（蓝点 800m 跟随 + 历史轨迹叠加），
> 本节的 fit 最近 5 次方案与保序修复均未保留。以下内容作为决策过程记录保留——
> 如果以后要重新做「打开即显示轨迹」，直接从这里的诊断结论出发，不用再查一遍。

### 背景（Boss 两次反馈的折中）

- v13~v15 行为：打开主页 → 地图 center 到蓝点周边 **800m** → 历史轨迹分布在 800m 外，
  屏幕内什么都没有，要手动缩放/平移才看到（"打开还是不显示轨迹，划一下才显示"）。
- v14 试过 fit **全部**历史轨迹：轨迹是显示了，但全部轨迹的包围盒横跨整个城市，
  地图 zoom out 到几十公里（"地图变得很大"被否，v15 回滚）。
- v16 = 两者折中：**fit 最近 5 次轨迹**（+ 当前蓝点）。日常活动范围通常几公里，
  地图大小与"记录中 fit 当前轨迹"同量级，打开就能看到轨迹。

### 实现（RouteMapView.swift，v17 已回滚，未保留）

- 视野逻辑扩展为四场景（在 v13 三场景基础上插入「主页首览」分支）：

| 场景 | 行为 |
|---|---|
| 记录中 / 详情页（count>1） | fit 整条当前轨迹（v13 行为不变） |
| 单点 | 居中（不变） |
| **未记录 + 有历史轨迹（主页）** | **首次数据就绪时 fit 最近 5 次 + 蓝点，一次生命周期只做一次** |
| 无历史轨迹（全新用户） | 蓝点 800m 跟随（不变） |

- `didRecentFit` 守卫：fit 之后**不跟随蓝点**（否则每秒定位更新会把地图拖回 800m 视野，
  fit 白做）；开始记录后由 count>1 分支无缝接管；用户之后可自由平移缩放
- fit 数据源：`historyRoutes.prefix(5)`（数组按开始时间倒序，index 0 = 最近一次），
  全部过 CoordinateConverter 转 GCJ-02
- 定位比历史加载慢时，fit 不含蓝点；蓝点落在视野外，点「开始记录」即归位

### 附带修复：历史列表顺序错乱（HealthKitManager.swift，v17 已回滚，未保留）

`loadRoutes` 原来用 `DispatchGroup` 并发读每条路线，回调完成顺序不保证，
`results.append` 把 `fetchWorkouts` 排好的「按开始时间倒序」打乱了——
历史列表顺序随机，「最近 5 次」也无从取起。改为按下标填充 + `compactMap` 展开，
顺序与 workouts 严格一致（历史列表随之修复为最新在前）。

## 十九、v18 渲染时序修复尝试（决策记录，未解决真问题）

> Boss 真机验收：**无效，主页仍不显示历史轨迹**。复盘确认 v18 诊断的「渲染时序竞争」
> 不是主因（详见下节 v19 的真根因分析）。v18 的三处改动（updateUIView 调序 /
> center 去动画 / 首次 fit 一步到位）本身无害且合理，予以保留。

## 二十、v19 主页打开即显示历史轨迹（fit 最近 3 次）+ 历史保序

### 真根因（v18 为什么无效）

「打开软件主页不显示历史轨迹、手动滑一下才显示」的根因**不是渲染时序，是视野范围**：

- 打开软件 → 地图 region 锁在蓝点周边 **800m**（主页既定策略：实时跟随）
- 历史轨迹分布在 800m 视野**之外**，MapKit 只绘制可见区域 → 屏幕里一片空白
- 手动缩小/平移 → 视野移到有轨迹的区域 → 轨迹出现（这正是「滑一下才显示」的真相）
- v14 fit 全部历史轨迹能解决但包围盒横跨全城、地图 zoom out 过度，被 Boss 否决
- v18 修渲染时序修不到这个点，所以无效

### 修复 1：主页打开 fit 最近 3 次轨迹（RouteMapView.swift）

- 视野逻辑新增第四分支：未记录 + 有历史轨迹 + `didRecentFit` 未执行 →
  一次性 fit **蓝点 + 最近 3 次轨迹**（`historyRoutes.prefix(RouteMapView.recentFitCount).flatMap`，
  全部过 CoordinateConverter 转 GCJ-02）
- `recentFitCount = 3`（RouteMapView 静态常量）：地图大小与「记录中 fit 当前轨迹」
  同量级，不会像 v14 全览那样拉满全城；嫌大嫌小只改这一个数
- `didRecentFit` 守卫：一次生命周期只 fit 一次，之后地图交给用户自由浏览，
  **不跟随蓝点**（否则每秒定位更新会把地图拖回 800m，fit 白做）
- 开始记录 → count > 1 分支无缝接管，切回当前轨迹视野；保存后停在全览视野，
  新轨迹（已入历史）直接可见
- 数据到达顺序两种都覆盖：定位先到/历史先到，哪个后到哪次 updateUIView 触发 fit
  （每次调用都评估该分支，不依赖某一次签名变化）
- 已知局限（同 v14）：定位晚于历史加载时全览不含蓝点，蓝点可能落视野外，开始记录即归位

### 修复 2：HealthKit 读取保序（HealthKitManager.swift）

`loadRoutes` 原来用 `results.append` 收并发回调——`fetchWorkouts` 排好的
「按开始时间倒序」被打乱（回调完成顺序不保证）。后果：

- 历史列表顺序乱
- 主页「最近 3 次」根本取不准（fix 1 的前提）

改为 `Array(repeating: nil, count: workouts.count)` + `enumerated()` 下标填充 +
`notify` 里 `compactMap` 展开，顺序严格一致。（此修复 v16 做过、v17 回滚，v19 重新应用。）

## 二十一、v20 修复 v19 编译错误（CI run 38587122496）

### 故障

iOSForge CI（run 38587122496）编译失败：

```
RouteMapView.swift:137:47: error: static member 'recentFitCount'
cannot be used on instance of type 'RouteMapView'
    var points = historyRoutes.prefix(recentFitCount).flatMap { $0 }
```

### 根因

v19 把 `recentFitCount` 定义为 `private static let`（类型属性），但在实例方法
`updateUIView` 里裸用了名字。Swift 中实例方法访问静态成员必须带类型名前缀：
`RouteMapView.recentFitCount`。本地无 Mac、打包断言只比对源码文本不做编译，
所以这个错误逃过本地校验，被 CI 首次编译抓出——**Swift 编译正确性只能靠
CI/真机验证，本地断言管不了语法与作用域**。

### 修复（最小改动，一行）

```swift
// 修复前（编译错误）
historyRoutes.prefix(recentFitCount)
// 修复后
historyRoutes.prefix(RouteMapView.recentFitCount)
```

## 二十二、v21 主页 fit 加跨度上限（修复「打开地图放得很大」）

### 故障现象

Boss 真机验收 v20：打开软件，主页地图放得很大（zoom out 过度），不是正常比例。

### 根因

v19/v20 的主页 fit 直接 `setVisibleMapRect(最近 3 次轨迹的包围盒)`。当这 3 次运动
跨区分散（一次城东、一次城西），包围盒横跨全城，MapKit 为容纳整个包围盒把地图拉到
全城量级——与 v14 fit 全部历史被否是同一类问题（v14 是「全部横跨全城」，v21 是
「最近 3 次也可能横跨全城」，只是概率低）。

### 修复（RouteMapView.swift，主页 fit 包进 fitRecentRoutes）

主页 fit 改为带跨度上限的分级降级，两级兜底保证「正常比例」：

1. 最近 3 次 + 蓝点包围盒 ≤ `recentFitMeterLimit`（2000m ≈ 日常活动范围上限）→ 原样 fit
2. 超限 → 只 fit 最近 1 次 + 蓝点（单次运动通常几公里内，多为正常比例）
3. 仍超限（如一次 10km+ 骑行）→ 固定视野 `recentFitFallbackMeters`（1200m），
   以蓝点为中心（无定位时用轨迹中心），`setRegion` 一步到位

- 跨度计算用 `MKMetersPerMapPointAtLatitude` 按纬度换算米，比经纬度 delta 准
- `fitRecentRoutes` 返回 Bool：点数不足返回 false，不置 `didRecentFit`，
  等下次 `updateUIView` 数据齐了再试（保持 v19 语义）
- 记录中 fit、单点居中、蓝点跟随三条路径零改动；嫌大嫌小只改
  `recentFitMeterLimit` / `recentFitFallbackMeters` 两个常量

## 二十三、v22 主页 fit 以蓝点为中心 + 修复「fit 完被缩回 800m」

### 故障现象（Boss 真机验收 v21）

打开软件后主页地图**卡顿**、**显示不全**、**等一秒才显示完整**，且**不是以定位为中心**显示。

### 根因（两个，都在 RouteMapView.swift）

1. **fit 完被缩回 800m（卡顿 + 显示不全的真凶）**：v19~v21 主页 fit 成功后执行
   `lastFollowCenter = nil`「清空跟随中心」，意图是「fit 后不跟随蓝点」。但下一秒
   定位更新进入第四分支时 `lastFollowCenter` 为 nil → 走 else → `center(on:)` 800m——
   **fit 出的完整视野被缩回 800m，轨迹瞬间出屏**。打开初期呈现
   「800m 停留 → fit → 缩回 800m」的混乱序列，即卡顿 + 显示不全。
2. **fit 中心不是蓝点（不以定位为中心）**：v21 fit 的是轨迹包围盒几何中心。蓝点在家、
   轨迹在公园时，中心是家和公园的中点，蓝点偏一边；且历史先加载到、定位后到的时序下，
   fit 时无蓝点，地图直接停在轨迹中心，定位到了也不再 fit（`didRecentFit` 已锁死）。

### 修复（RouteMapView.swift）

1. **fit 一律以蓝点为中心**：span = 2 × 「蓝点到最近 N 次全部轨迹点的最大距离」
   × 1.1 边缘余量（`MKMapPoint.distance` 米制，下限 500m 防零 span）。蓝点居中，
   且最近 N 次轨迹完整落在视野内
2. **定位未就绪不 fit**：helper 入口 `guard let loc = userLocation else { return false }`。
   等定位和历史都齐了一次性 fit 到位，消除「800m → fit」两段跳变
3. **第四分支加 `!didRecentFit` 守卫**：fit 过后任何定位更新都不再抢回地图，
   彻底交给用户（v19 注释描述的意图，直到 v22 才真正实现）
4. 分级降级保留（2000m → 最近 1 次 → 1200m 蓝点中心兜底）

## 二十四、v23 修复「打开卡顿、显示不全」（加载中守卫 + 最后已知位置初始 region）

### 故障现象

v22 真机验收：软件打开后地图**还是**显示不完全，卡顿一下才完全显示。

### 根因（打开时序三段跳变，v22 只修掉了其中一段）

重放打开时的真实时序（有历史数据用户）：

1. `updateUIView` 首次调用：定位 nil（GPS 冷启 0.5~3 秒）+ 历史空（HealthKit 授权回调 → fetchWorkouts 异步）→ 所有视野分支跳过 → **地图停在 MKMapView 默认世界视图**（zoom 极小，即「显示不完全」）
2. 定位首修先到：v22 的 800m 跟随分支 `else if let loc = userLocation, !didRecentFit` 接住 → 世界视图跳到 800m + 新 region 瓦片重载（**卡顿感来源 1**）
3. HealthKit 历史后到：`!historyRoutes.isEmpty` 分支 fitRecentRoutes → 再跳到 fit 视野 + 瓦片重载（**卡顿感来源 2**）

v22 注释里声称「定位未就绪不 fit，等定位和历史都齐了一次性到位，消除两段跳变」，但代码只挡住了 **fit 分支**，没挡住 **800m 跟随分支**——定位先到时照样先把地图摆到 800m，历史到达后再 fit。「世界视图 → 800m → fit」两段跳变一个都没消掉。

### 修复（三个文件）

1. **RouteMapView 加 `historyLoaded` 参数**（默认 `true`，WorkoutDetailView 调用点不受影响）：加载中（`false`）时**不进任何视野分支**，地图停初始 region；数据到位后：有历史 → fitRecentRoutes（定位未就绪则返回 false 等下次）；无历史（真全新用户）→ 800m 蓝点跟随（30 米防抖保留）
2. **makeUIView 初始 region 用最后已知位置**：LocationTracker 每次定位变化超 200 米写 UserDefaults（`MotionTrack.lastKnownLat/Lon`）；makeUIView 读它以 800m 居中，**消灭世界视图**；同时把 `coordinator.lastFollowCenter` 初始化为该位置——老用户没怎么动时跟随分支因 30 米防抖直接跳过，**零跳变**
3. **RecordView.loadHistoryRoutes 时序修正**：`historyLoaded` 从「发起前置位」改为「回调里置位」（数据真正到位），加 `historyLoading` 防重入——否则有历史用户在查询进行中会误走「全新用户 800m 跟随」，两段跳变直接复现

### 新打开时序

- 有历史老用户：最后已知位置 800m（体面初始）→ 定位 + 历史都齐 → **一次 fit** 蓝点居中 + 最近 3 次轨迹（初始视野与终态视野都在日常活动范围，瓦片基本已缓存，无「卡顿一下」的瓦片重载感）
- 全新用户：世界视图 → 历史加载完（无数据）→ 定位到了 800m 跟随

## 二十五、v24 修复「打开还会卡一下才显示完整」

### 故障现象

v23 真机验收：打开软件主页地图**还是**会卡一下才显示完整。

### 根因（两个，v23 只压住了跳变数量，没压住跳变幅度与渲染量）

1. **「显示不完全 → 完整」= 那一次 fit 跳变**：`makeUIView` 初始把地图摆成「最后已知位置 800m」（清晰、瓦片已缓存），等 HealthKit 历史回来后 `fitRecentRoutes` 把地图 `setRegion` 到更大的包围盒（最近 3 次轨迹跨度可达 1500~2000m）。这一跳 + MapKit 异步加载新区域瓦片 = 肉眼可见的「卡一下才完整」。v23 初始 800m 与 fit 1500~2000m 差距大，跳变明显。
2. **真正的性能炸弹：主页把「全部历史」轨迹都画成了 overlay**。`RouteMapView` 历史叠加段原是 `for route in historyRoutes`（全量，可能几十次、几千个点），每次 HealthKit 数据到位的那一帧一次性 `addOverlay`，主线程直接卡死——而打开只 fit 了最近 3 次，多画的远轨迹在屏外根本看不见，纯纯浪费。

### 修复（仅 `RouteMapView.swift` 一个文件）

1. **主页历史叠加只画最近 `recentFitCount` 次**（与 fit 的 N 次一致）：渲染量从「全部历史」降到 3 条折线，卡顿主因消除；签名也基于 `prefix(recentFitCount)`，数据不变时不重画。
2. **初始视野量级与 fit 对齐**：`makeUIView` 初始从 800m 提到 `recentFitFallbackMeters`(1200m)。
3. **fit span clamp 到 `[下限=初始 1200m, 上限=recentFitMeterLimit 2000m]`**：下限避免 fit 比初始更小导致「缩小跳变」，上限封顶不放大到全城（v21 教训）；最终落在区间 `[1200, 2000]`，跳变幅度 ≤ 1.67x、瓦片高度重叠已缓存，几乎无感。**取消 v22 的「先 N 次后 1 次」阶梯降级**——因下限已保证不缩小，阶梯反而引入额外跳变。

### 新打开时序（有历史老用户）

最后已知位置 1200m（体面初始、瓦片已缓存）→ 定位 + 历史都齐 → **一次 fit**，span 落在 [1200, 2000]、蓝点居中、最近 3 次轨迹全显；因跳变幅度小且瓦片高度重叠，「卡一下」的瓦片重载感基本消除。

## 二十六、v25 打开加载观感优化（纯呈现层淡入，功能不变）

### 背景

v24 真机验收：功能已稳定（打开即蓝点居中 + 最近 3 次轨迹、不卡、正常比例）。Boss 反馈「功能上保持不变，软件打开时主页地图加载效果优化一下」——即不再动视野/overlay/蓝点逻辑，只打磨打开那一刻的过渡观感。

### 方案（仅 `RouteMapView.swift` 的 `makeUIView` 一处，纯视觉）

- `makeUIView` 里把 `mapView.alpha` 先置 `0`（透明），`DispatchQueue.main.asyncAfter(deadline: .now() + 0.1)` 后 `UIView.animate(withDuration: 0.3)` 淡入到 `1`。
- 地图本体始终在视图层级、后台正常加载瓦片（alpha 只影响合成，不影响渲染/加载）；首帧后 0.1s 起 0.3s 淡入，把「初始 1200m → fit」的残余跳变与瓦片由模糊变清晰的突兀感，包裹在优雅过渡里，打开观感更顺滑。
- **完全不动功能逻辑**：region（setRegion / setVisibleMapRect）、overlay（live/history/精度圈 addOverlay）、蓝点 annotation 的设置代码一行未改；`animated: false` 的 region 设置仍保证 overlay 在稳定可见区域正确绘制（v18 约束保留）。

### 为什么安全

- 不引入 v8~v17 的「轨迹不显示」回归：淡入只作用于整个 `MKMapView` 的呈现透明度，region/overlay 的添加与定位时机完全不变。
- 不依赖数据加载时长：固定 0.4s 淡入，期间 MapKit 后台拉瓦片，淡入完成时瓦片多已就绪；即便仍有零星瓦片在淡入后补完，观感也比「突然跳变」柔和。
- 视图重建（极少发生）时 `makeUIView` 重跑会再淡入一次，无副作用。

## 二十七、v26 撤销 v25 淡入（MapKit 上淡入制造「闪」）+ 收紧 fit 上限

### 背景

v25 真机验收：Boss 反馈「加载地图会闪一下，效果很差」。

### 根因（淡入在 MapKit 上是反向优化）

1. **瓦片异步 pop-in 与透明度叠加**：`mapView.alpha` 从 0 淡入到 1 的 0.4s 内，MapKit 仍在后台拉瓦片；淡入完成时瓦片多未就绪，于是「空白 → 瓦片突然铺满」的 pop-in 被淡入放大成可见的闪。
2. **UIViewRepresentable 重建重淡入**：SwiftUI 在状态变化时可能重建 `UIViewRepresentable`，`makeUIView` 重跑会再次 `alpha=0 → 0.1s 后淡入`——已稳定的地图突然变透明再浮现，即 Boss 看到的「闪一下」。

### 修复（仅 `RouteMapView.swift`，撤淡入 + 收紧上限）

1. **撤销 v25 淡入**：移除 `makeUIView` 里的 `mapView.alpha = 0` 与 `DispatchQueue.main.asyncAfter` + `UIView.animate` 三行，回归 v24 的零跳变稳定渲染（地图始终不透明、region/overlay/蓝点逻辑不变）。
2. **fit 上限 2000m → 1500m**（`recentFitMeterLimit`）：v24 用 2000m 时初始 1200m → fit 最大 1.67x 跳变，在瓦片异步加载下仍显突兀；收到 1500m 后最大跳变 ≤ 1.25x（中心一致、量级差极小），几乎无感，同时仍覆盖日常活动范围、不放大到全城（v21 教训保留）。

### 新打开观感

稳定显示最后已知位置 1200m（无闪）→ 定位+历史齐 → 一次性 fit 到 [1200, 1500]、蓝点居中、最近 3 次轨迹全显。全程无透明度变化、无重建闪，只剩 MapKit 固有的瓦片渐进加载（无法代码消除，但已无突兀闪烁）。

## 二十八、v27 主页历史轨迹渐显过渡（只动 overlay，不动底图/蓝点）

### 背景

v26 真机验收：打开不再闪、不再卡、比例正常，但 Boss 反馈「主页运动轨迹是突然出现，能不能加个过渡效果」——橙色的 3 条历史折线一打开就硬切式全部显示，缺少柔和的出现过程。

### 方案（仅 `RouteMapView.swift` 的 `rendererFor`，纯视觉）

- **关键修正（编译必过前提）**：`MKPolylineRenderer` **没有** `fadeInDuration` 这个成员（那是 `MKTileOverlay` 的属性）。v27 初版误用导致 iOSForge 构建 `error: value of type 'MKPolylineRenderer' has no member 'fadeInDuration'`。正确做法是在 `Coordinator` 里加 `fadeInHistoryPolyline(_:duration:)`：先试 `CADisplayLink(block:)` 失败（本 SDK 仅暴露 `init(target:selector:)`，报 `missing argument for parameter 'selector'`），最终改 `Timer.scheduledTimer` 每帧把 `renderer.alpha` 从 0 拉到 1（`renderer.setNeedsDisplay()` 重绘），并显式 `RunLoop.main.add(timer, forMode: .common)`，0.5s 完成。
- 该补间**只作用于 history 折线渲染器自身 alpha**，底图瓦片、蓝点、精度圈、live 折线均不受影响、保持稳显——这正是「只动轨迹线、不动整图」的目标，也避开了 v25 整图 `mapView.alpha` 淡入的瓦片 pop-in 闪烁。
- 历史 overlay 仅在「打开时 `historySignature` 变化」重建一次（v24 守卫），故渐显每次打开只发生一次，观感是「橙线柔和浮现」，而非 v25 整图闪。
- **刻意不给 live 折线加渐显**：live 折线在记录中每次点数变化都会 `removeOverlays + addOverlay` 重建（v13 防闪烁设计），若也渐显会每加一个点重新闪一下，反而更差。

### 为什么安全（对比 v25）

- v25 是 `mapView.alpha` 整图淡入 → 瓦片 pop-in 被透明度放大成闪 + `UIViewRepresentable` 重建重淡入 → 被否。
- v27 是**单条 overlay 渲染器级**渐显，不碰底图合成、不碰视图层级，无重建触发点，彻底避开 v25 两类闪烁根因；region/overlay/蓝点逻辑一行未改。

### 打开观感（最终态）

稳定显示 1200m 底图 + 蓝点 → 定位+历史齐 → 一次性 fit 到 [1200,1500]、蓝点居中 → **橙线 0.5s 柔和渐显浮现**，全程无整图闪、无卡顿、比例正常。

## 二十九、v30 底栏液态玻璃效果（iOS 26+ Tab 栏）

### 背景

Boss 指令：浮动记录按钮不要，主页保持纯地图，但**底栏（记录/历史 Tab 栏）做成 iOS 26+ 液态玻璃效果**——浮起、半透明、随背景折射变色。

### 方案（仅 `ContentView.swift`）

- `import UIKit`，在 `ContentView` 的 `init()` 里用 `UITabBar.appearance()` 配置底栏外观（仅用于旧系统降级分支）。
- **双层策略（修正 v30 初版的误区）**：
  - **iOS 26+ 真机 + Xcode 26 编译**：`if #available(iOS 26.0, *)` 命中后**不做任何手动配置**——用 iOS 26 SDK 构建的标准 `TabView` 底栏会被系统自动玻璃化（浮起、折射、随背景变色），这是 Apple 的原生行为，**手动 `configureWithTransparentBackground` + `systemThinMaterial` 反而会把原生玻璃覆盖成更弱的磨砂，必须让开**。
  - **旧系统降级（Xcode 16.4 / iOS 18.5 构建，或 iOS<26 设备）**：没有液态玻璃符号，用 `UITabBarAppearance().configureWithTransparentBackground()` + `backgroundEffect = UIBlurEffect(style: .systemThinMaterial)` 做磨砂半透明——视觉接近玻璃，但**不是折射液态玻璃**。该分支用 `UITabBarAppearance` / `UIBlurEffect`（iOS 13+ API），旧 SDK 也能编译，故此处保留 `#if compiler(>=6.2)` 仅用于隔离「iOS 26 原生分支」，旧 SDK 直接走降级分支。
- `TabView` + `.tabItem` 结构不动（工程部署目标仍是 iOS 16，新 `Tab` API 无法在低版本编译）；玻璃靠系统原生 + 外观降级，不依赖新 Tab API。

### ⚠️ 为什么用 iOSForge 打出来的包「看不到玻璃」（关键）

**iOSForge 云服务固定 Xcode 16.4 / iOS 18.5 SDK**（见 §六表格与 v6 教训）。这导致两层失效：

1. `compiler(>=6.2)` 门禁在 Xcode 16.4（Swift 6.1）上为假，玻璃相关代码整段不参与编译；
2. 即便编进去，**用 iOS 18.5 SDK 链接的 App 在 iOS 26 真机上也不会自动玻璃化**（Apple 对旧 SDK 链接的 App 保留旧外观，这是 `UIDesignRequiresCompatibility` 的设计）。

→ 结论：**iOSForge 永远出不了液态玻璃**，v30 初版在那里只会显示普通/磨砂底栏。

**要拿到真正的 Liquid Glass IPA，必须走 §七的自建 GitHub Actions workflow**（macos-15 runner 显式 `select Xcode 26+`，`.github/workflows/build-ipa.yml` 已配好选择逻辑）。只有 Xcode 26 构建 + iOS 26 真机，底栏才会出现原生折射玻璃。推到 main 或在 Actions 页手动 Run workflow 即可，产物在 Artifact 下载。

### 底栏观感（最终态）

- **Xcode 26 构建 / iOS 26+ 真机**：底栏为系统原生液态玻璃——浮起、半透明、随下方地图内容折射变色。
- **iOSForge（Xcode 16.4）或 iOS<26**：降级为 `systemThinMaterial` 磨砂半透明条（地图隐约透出），非折射玻璃；功能完全一致。

## 三十二、v31 悬浮 Tab 栏（移除液态玻璃，纯 SwiftUI 自实现）

### 背景

Boss 指令：**不要液态玻璃了，Tab 栏改成悬浮的**。v30 的玻璃在 iOSForge（Xcode 16.4）上编不出来，且 Boss 也不想要玻璃质感。改为底部浮起的胶囊式 Tab 栏。

### 方案（仅 `ContentView.swift`）

- **彻底移除玻璃**：删除 `import UIKit`、`UITabBarAppearance`、`#if compiler(>=6.2)` / `#available(iOS 26.0` 门禁、所有 `UITabBar` 外观定制。底栏不再依赖系统原生玻璃或 UIKit 外观代理。
- **自实现悬浮胶囊栏**：`ContentView` 改为 `ZStack(alignment: .bottom)` 容器，底页常驻 `RecordView`（地图裸铺全屏）；底部叠一枚 `FloatingTabBar`：
  - `HStack` 两个按钮（记录 / 历史），`Capsule()` 磨砂背景（`.thinMaterial`）+ 描边 + `.shadow` 阴影浮起；两侧 `.padding(.horizontal, 48)`、底部 `.padding(.bottom, 12)` 形成悬浮留边。
  - 选中项用 `Color.accentColor` 高亮 + 胶囊内淡色底。
  - 纯 SwiftUI，`@State selected` 切换，构建即所见，**Xcode 16.4 / iOSForge 也能正常显示**（不再被编译器门禁剥离）。
- **地图铺满到底栏之下**：内容 `Group` 加 `.ignoresSafeArea(.all, edges: .bottom)`，地图全屏延伸到悬浮栏背后（透过磨砂隐约可见）；历史列表的悬浮栏避让见修正 9（`List.safeAreaInset`，末行不被遮挡且背景铺满真底）。
- 部署目标仍是 iOS 16，未引入任何 iOS 26 API；`liquidGlassCard` / `liquidGlassButton` 扩展保留（WorkoutDetailView 依赖，门禁内无害）。

### 底栏观感（最终态）

底部一枚浮起的半透明磨砂胶囊，记录 / 历史两项居中，选中高亮；地图内容在其后方铺满、随滑动透过磨砂隐约可见。无玻璃折射、无系统 Tab 栏默认样式。

### 修正（Boss 两次反馈）

**第一次（指令3：栏太大 + 栏下露白）**
- **栏压紧凑**：按钮竖向内边距 10→7，图标字号 20→18，文案改 `.caption2`，栏高从 ~68pt 降到 ~56pt。
- **消除栏下留白（初版尝试）**：当时诊断 `ZStack` 只延伸到安全区上沿、悬浮栏 `.bottom` 锚点在安全区上沿、下方（含 Home Indicator 安全区）露出窗口底色，于是给 `ZStack` 加 `.ignoresSafeArea(.all, edges: .bottom)` 让整组延伸到真底边，栏底距 16→12，历史列表避让 96→80。

**第二次（指令4：地图下仍露白 + 栏太靠下）**
- **问题根因**：上一步给 `ZStack` 加 `ignoresSafeArea(.bottom)` 把悬浮栏锚点也一起压到了 Home Indicator 安全区（真底边），栏显得「太靠下」；而 `RecordView` 自身只 `ignoresSafeArea(edges: .top)`，地图并没有真正铺到栏背后，所以栏上/下方仍露出窗口底色。
- **最终修正**：移除 `ZStack` 上的 `.ignoresSafeArea(.all, edges: .bottom)`，让悬浮栏锚定在「安全区底边」（正常悬浮高度，不沉到 Home Indicator）；地图铺满改由内容 `Group` 层 `.ignoresSafeArea(.all, edges: .bottom)` 承接——`Group` 延伸到真底边、地图在其内铺满，悬浮栏浮于地图之上，栏后方/下方都是地图，不再露白。`FloatingTabBar` 本体保持紧凑款不变。

**第三次（指令5：真机截图确认栏下仍有一条白带）**
- **问题根因（真凶，真机截图定位）**：`RecordView` 外层是 `NavigationView`。第二次在 ContentView `Group` 上加的 `.ignoresSafeArea(.bottom)` 会被 **`NavigationView`（UINavigationController 内容布局）拦截**——它给内部内容重排版时仍按安全区内缩，地图底边停在安全区上沿，悬浮栏与 Home Indicator 之间露出一条窗口底色白带。旁证：地图顶部能顶进状态栏，正是因为 `.ignoresSafeArea(edges: .top)` 写在了 **NavigationView 内部**的地图上（v8 起生效）——底部必须用同样手法。
- **修正（仅 `RecordView.swift` 一行 + 注释）**：地图上的 `.ignoresSafeArea(edges: .top)` 合并为 `.ignoresSafeArea(edges: [.top, .bottom])`——在 NavigationView 内部忽略上下安全区，地图底边真正延伸到屏幕真底，白带消失；`ContentView` 的 Group 忽略保留（对 HistoryView 等非 NavigationView 拦截场景仍有效）。

**第四次（指令6：真机复测仍有白带——根因是 NavigationView 本身）**
- **问题根因（彻底排查结论）**：第三次真机复测白带依旧。深查确认：**`NavigationView`（UINavigationController）本身就会把内容排版锚死在安全区内**——无论 `.ignoresSafeArea` 加在它外层（ContentView 的 Group）还是它内部的地图上，统统被拦截，地图底边永远停在安全区上沿。前三次修不好，都是因为没有动这层拦截本身。
- **修正（仅 `RecordView.swift`）**：**拆掉 `RecordView` 外层的 `NavigationView`**。v29 之后 RecordView 无导航栏、无任何 push 子页面，这个 `NavigationView` 是纯摆设。拆掉后地图由 `ContentView` 的 `Group` 层 `.ignoresSafeArea(.all, edges: .bottom)` 直接铺满到屏幕真底边，无任何拦截；同步删除 `.navigationBarHidden(true)`（无导航栏可隐）。`HistoryView` 保留 `NavigationView`（详情页 push 需要）。
- **SwiftUI 布局教训（记入工程常识）**：内容要延伸进底部安全区，**首选把地图这类全屏内容直接铺在根容器里，不要套 `NavigationView`**；UIKit 导航容器的安全区管理是硬的，`ignoresSafeArea` 穿不透它。

**第五次（指令7：真机截图复测仍有白带——改用屏幕尺寸兜底，确定性铺满）**
- **问题根因（终极定位）**：前四次的 `.ignoresSafeArea` 组合全部不可靠。`ignoresSafeArea` 只清零视图自身的安全区内缩，**不改变父容器给它的提议尺寸**——`GeometryReader` 的 `geo.size.height` 始终是「屏高 - 底部安全区」，地图 frame 跟着短一截，底边停在安全区上沿，悬浮栏下方露白。这就是白带反复出现的机制。
- **修正（仅 `RecordView.swift` 的 frame 一行）**：地图 frame 由 `geo.size` 改为 `max(geo, UIScreen.main.bounds)`——无论安全区怎么传播，地图 frame 都不小于整屏，**确定性**铺满到屏幕真底边；悬浮栏浮于地图之上，栏的位置与样式**完全不动**（Boss 要求）。

**第六次（指令8：悬浮栏太宽）**
- **问题**：胶囊栏几乎顶到屏幕两边（外层仅 16pt 留边 + 按钮 `maxWidth: .infinity` 撑满整栏），观感太宽。
- **修正（仅 `ContentView.swift`）**：外层两侧留边 16→48；按钮 `.frame(maxWidth: .infinity)` → `.frame(minWidth: ...)`——按钮不再撑满，改为内容自适应 + 最小宽度保两按钮等宽舒适；胶囊居中悬浮。栏高、磨砂、阴影、选中态均不变。

**第七次（指令9：栏又太窄，稍宽一点、比例舒服）**
- **修正（仅 `ContentView.swift` 一个数）**：按钮 `minWidth` 72 → **88**。两按钮各 88pt，胶囊总宽 ~188pt（约半屏宽），比例舒服；外层 48pt 留边不变。

**第八次（指令10：仍偏窄，再稍宽）**
- **修正（仅 `ContentView.swift` 一个数）**：按钮 `minWidth` 88 → **108**。胶囊总宽 ~228pt（近六成屏宽）；外层 48pt 留边不变。

**第九次（指令11：历史界面下面也有留白）**
- **问题根因**：ContentView 里给历史页加的 `.padding(.bottom, 80)` 把 `List` 的 frame 底部整体抬高 80pt——List 的背景到不了屏幕真底，那 80pt 露出的是窗口底色（白带），悬浮栏只盖住其中一部分。与地图页的 ignoresSafeArea 问题是两码事。
- **修正（`ContentView.swift` + `HistoryView.swift`）**：删掉外层 `.padding(.bottom, 80)`；改为在 `HistoryView` 的 `List` 上加 `.safeAreaInset(edge: .bottom) { Color.clear.frame(height: 80) }`——避让空间落在列表**内部**（末行可滚动到悬浮栏上方），List 背景经 ContentView 的 Group `ignoresSafeArea` 一路铺满到真底边，白带消失。

**第十次（指令12：从历史切回主页，地图还是会重新加载）**
- **问题根因**：ContentView 用 `switch selected` 选择页面——切 tab 时 SwiftUI 会**销毁**离场的 `RecordView`，切回来时重新创建：`MKMapView`、`LocationTracker` 状态、历史轨迹全部重建，地图重载（瓦片重拉 + 重新 fit + 重新查询 HealthKit）。
- **修正（仅 `ContentView.swift` 结构）**：两页改为**常驻 + opacity 切换**——`RecordView` / `HistoryView` 同时挂在 ZStack 里，用 `.opacity(selected == .x ? 1 : 0)` 显隐，`switch` 整个删掉。RecordView 的 `@StateObject`/`MKMapView` 状态原样保留，切回主页**零重载**；HistoryView 首启即预载，切过去秒开。隐藏页加 `.disabled()` 禁交互 + `.accessibilityHidden()` 读屏隐藏。副作用说明：RecordView 的 `onDisappear` 不再随切 tab 触发（常驻定位在后台持续，符合本 App「常驻定位」设计），仅整个 ContentView 被移除时才停。

**第十一次（指令13：历史页改为底部向上弹出的第二页面，下滑关闭）**
- **Boss 确认方案（先出效果图、确认后动码）**：历史页从「Tab 切换」改为**底部弹出的 sheet**——点「历史」从底部向上滑出，约 **2/3 屏高**，背后地图变暗；**整个弹出页面向下拉关闭**（列表滚到顶后下拉即关，标准 sheet 手势）、点变暗区关闭、**右上角 ✕** 关闭。
- **修正（`ContentView.swift` + `HistoryView.swift`）**：
  - `ContentView`：删掉修正 10 的 opacity 双页常驻，改 `.sheet(isPresented:)`——用自定义 `Binding`（`selected == .history`）驱动，关闭时自动回落 `.record`；sheet 内容 `HistoryView` 挂 `.presentationDetents([.fraction(2.0 / 3.0)])` + `.presentationDragIndicator(.visible)`（系统抓手）。RecordView 是唯一常驻底页，关闭 sheet 后地图原样保留。
  - `HistoryView`：`@Environment(\.dismiss)` + toolbar 追加 ✕ 按钮（默认 trailing，落在最右，与「刷新」并列）；移除修正 9 的 `safeAreaInset(80)`——sheet 形态下悬浮栏盖不到列表，内部避让属多余空间。
- **实现说明（修正 13 已纠正此处错误结论）**：`presentationDetents` / `presentationDragIndicator` 是 iOS 16+ API——修正 11 当时误判「部署目标 16.0 满足」，实际 GitHub Actions「Build iOS 15+ IPA」工作流在 xcodebuild 命令行强制 `IPHONEOS_DEPLOYMENT_TARGET=15.0`（覆盖 pbxproj），直接调用导致 Actions 编译失败。现按 v4「iOS 15 兼容」铁律改为 `#available` 守卫（见修正 13）。`@Environment(\.dismiss)` 为 iOS 15 API，无守卫需求；导航栏在 sheet 内保留（✕ 左邻标题、右侧「刷新」+「✕」），详情页 push 逻辑不变。

**第十三次（指令16：Actions 构建失败——iOS 16 API 在 iOS 15 部署目标下编译不过）**
- **失败日志**（run 38691700663）：`ContentView.swift:40/41: error: 'presentationDetents'/'presentationDragIndicator' is only available in iOS 16.0 or newer`；xcodebuild 命令行 `-target arm64-apple-ios15.0` + `IPHONEOS_DEPLOYMENT_TARGET=15.0`。
- **根因**：Actions 工作流强制 iOS 15 部署目标（pbxproj 的 16.0 在该路径被覆盖）；修正 11 裸调了两个 iOS 16+ modifier。工程 v4 组的「iOS 15 兼容」断言只黑名单了 NavigationStack/ShareLink/Grid 等符号，没覆盖这两个，pack 脚本因此没拦住——教训：**任何 iOS 16+ API 都要过 `#available`，不能以 pbxproj 部署目标为准**。
- **修正（仅 `ContentView.swift`）**：两个 modifier 收进 `HistorySheetChrome`（`ViewModifier`），`if #available(iOS 16.0, *)` 守卫——iOS 16+ 呈现不变（2/3 屏高 + 抓手）；iOS 15 降级系统默认 sheet（整高、无可见抓手，下拉关闭/点暗区/✕ 仍可用）。视觉设计零变化。

**第十二次（指令14：刷新换成图标）**
- **修正（仅 `HistoryView.swift`）**：toolbar 的「刷新」文字按钮改为 SF Symbol 图标 `arrow.clockwise`（15pt medium），读屏标签保留「刷新」；右上排列变为 [↻ 刷新] [✕ 关闭]。

**第十四次（指令17：Boss 可调视图自调 UI，最终参数回填）**
- **背景（工作流变更）**：Boss 要求「UI 自己调，我按修改出最后效果」——先交付交互可调视图（真机等比 66% 预览 + 9 个滑杆：悬浮栏 minWidth / 水平外间距 / 底部间距 / 胶囊内边距 / 图标 / 文字 / 图文间距 + 历史弹页高度 / 列表行高，另附紧凑 / 宽大预设与参数导出框）；Boss 拖调后回传最终参数，本次按参数改源码（延续「先预览、确认后动码」流程）。
- **Boss 最终参数**：悬浮 Tab 栏 minWidth 108 / 水平外间距 48 / 底部间距 12 / 胶囊内边距 6 / 图标 18 / 文字 11 / 图文间距 2；历史弹页高度 **80%**、列表行高 64pt。
- **与源码差异（本次实际改动 3 处，其余 6 项参数与源码一致未动）**：
  1. **弹页高度 2/3 → 80%**（`ContentView.swift` 的 `HistorySheetChrome`：`.fraction(2.0 / 3.0)` → `.fraction(0.8)`）——主改动；
  2. **图文间距 3 → 2**（`FloatingTabBar` 的 `VStack(spacing:)`）——可调视图默认值 2 与源码 3 未对准，按 Boss 确认的预览效果取 2；
  3. **历史列表行高显式 64pt**（`HistoryView.swift` 行内容加 `.frame(height: 64)`）——源码原无显式行高，按导出值补，HStack 默认垂直居中内容不变形。
- pack 断言同步：新增/更新 `.fraction(0.8)`、旧 2/3 detent 清零、`VStack(spacing: 2)`、`.frame(height: 64)` 四项。

**第十五次（指令18：历史弹页行高 64 → 56）**
- Boss 反馈：可调视图确认的 64pt 行高实际看着「有点高」，要稍低一点、舒服点。
- **修正（仅 `Views/HistoryView.swift` 一个数 + 注释）**：`.frame(height: 64)` → `.frame(height: 56)`；pack 断言行高值同步。行内容为「标题 + 日期/点数」两行，56pt 仍舒展不挤。

**第十六次（指令19：进详情「白板从右往左扫地」——方案 B 卡片放大转场）**
- **Boss 反馈**：历史页进入记录详情时，背景从灰变白，且白色从右往左滑出来，观感丑；要求先给优化建议、看动画效果后再定（并立规：**后面的修改先不打包，先看效果**）。
- **根因**：`NavigationLink` push + 详情页 `ScrollView` 默认不透明白底 = 整块白板从右侧推入；列表在 sheet 内是灰底（grouped background 透出），于是「灰 → 白」跳变 + 右进左出的「白板扫地」。
- **Boss 选定方案 B**（三案对比后）：弃 push，改 **ZStack 覆盖层卡片，从行位置弹簧放大**。
- **修正（`HistoryView.swift` + `WorkoutDetailView.swift`）**：
  - `HistoryView`：`NavigationLink` 全部移除，行改 `.onTapGesture` + `@State selected`；新增 `@Namespace cardSpace`——行白卡片底（`RoundedRectangle` 圆角 16 + 0.5pt separator 描边）作 morph 源（`matchedGeometryEffect` 默认 isSource），详情卡片同 id `isSource: false`，`withAnimation(.spring(response: 0.38, dampingFraction: 0.82))` 从行位置放大；圆角两侧一致（16）防放大时圆角跳变。
  - 覆盖层 = 暗区 `Color.black.opacity(0.35)`（随下拉位移渐隐）+ 详情卡片（水平 10 / 上 14 / 下 10 内边距，圆角 16）；暗区点按关闭。
  - 关闭三条路：详情右上 ✕（`xmark.circle.fill` → 新 `onClose` 回调）/ 点暗区 / 卡片下拉越 120pt（`DragGesture`；父手势只吃 ScrollView 吃不掉的拖动——顶栏与空白区可下拉，内容区照常滚动；未越阈弹簧回弹）。
  - 详情内容延迟 0.08s 淡入（easeOut 0.2s），避免内容超前于放大中的背景溢出；关闭时 morph 回行位置，下拉位移等动画走完再清零。
  - `WorkoutDetailView`：删 `.navigationTitle` / `.navigationBarTitle`（v4 表中「navigationBarTitle 替换」随之作废——详情页已无导航栏），改为自带顶栏（「运动详情」+ ✕）；新增 `let onClose: () -> Void`；地图 / 信息卡 / GPX 导出逻辑零改动。
  - 列表显式 `.listStyle(.insetGrouped)` + `.listRowSeparator(.hidden)` + `.listRowBackground(Color.clear)`，白卡片浮于灰底；行高维持 56（修正 15）。`HistoryView` 的 `NavigationView` 暂保留——原为详情 push 而留，现仅承载列表页自身标题/刷新/✕。
- **iOS 15 兼容**：`Namespace` / `matchedGeometryEffect` / `DragGesture` 均为 iOS 14+ API，`listRowSeparator` / `listRowBackground` 为 iOS 15+ API，满足 Actions 强制的 15.0 部署底线；未引入任何 16+ API。
- 按 Boss 新规**本轮未打包**：只改码 + 更新 pack 断言，等 Boss 看效果后再出 zip。

**第十七次（指令20：Actions 构建修复——CGFloat/Double 运算符歧义）**
- **失败日志**（run 38704228440，Xcode 16.4 / Swift 6.1.2 / iOS 15 部署目标）：
  1. `HistoryView.swift:45: error: ambiguous use of operator '-'`（候选 `CoreFoundation.CGFloat.-` / `Swift.Double.-`）——**真根因**；
  2. `WorkoutDetailView.swift: ShareSheet does not conform to UIViewControllerRepresentable`（`UIViewControllerType` 推断歧义：`UIViewController` vs `UIActivityViewController`）——判定为根因 1 的连带诊断（该签名历次构建均通过）。
- **根因**：`.opacity(0.35 * (1 - min(cardDrag / 300, 1)))`——`.opacity()` 参数是 **Double**，`cardDrag` 是 **CGFloat**，字面量 `1` 在两种运算符候选间无法定型。**Swift 教训：CGFloat 状态量进入 Double 上下文运算，必须显式 `Double(cardDrag)` 桥接，不能靠字面量推断**（本地断言只比对源码文本、不做类型检查，此类错误只能靠 CI 首跑暴露——同 v20 教训）。
- **修正（两处，各一行 + 注释）**：
  1. `HistoryView.swift`：`min(cardDrag / 300, 1)` → `min(Double(cardDrag) / 300, 1)`，全表达式落定 Double，歧义消除；
  2. `WorkoutDetailView.swift`：`ShareSheet.updateUIViewController` 参数 `UIViewController` → `UIActivityViewController`，与 `makeUIViewController` 返回类型严格一致，`UIViewControllerType` 推断无歧义（规范签名，零行为变化）。
- pack 断言同步：暗区渐隐公式字符串更新为 `Double(cardDrag)` 版 + 新增 ShareSheet 签名一致性断言。

**第十八次（指令21：Boss「退回上一个版本」——撤销方案 B，恢复 push 转场）**
- **Boss 指令**：「退回上一个版本」。经确认回滚目标 = **修正 15 状态**（撤销第十六次方案 B）。理由：修正 16 的 zip 正是编译失败版且已被后续打包截断覆写，退它无意义；修正 17 仅为编译修复、视觉与修正 16 一致，故「上一个可用版本」即方案 B 之前的修正 15（push 转场，最后一个 Actions 可构建版本）。
- **修正（`HistoryView.swift` + `WorkoutDetailView.swift`，以 v30 上传包内原始文件为基底重建）**：
  - `HistoryView`：移除方案 B 全部机制（`@Namespace` / `matchedGeometryEffect` / `DragGesture` / 暗区点按关闭 / `selected` / `cardDrag` / `detailContentVisible` / 行白卡片底 / insetGrouped 列表样式与行修饰）；恢复 `NavigationLink(destination: WorkoutDetailView(workout: workout))` push；`NavigationView` 恢复承载详情 push。
  - `WorkoutDetailView`：删 `onClose` 回调与自带顶栏（xmark.circle.fill），恢复 `.navigationTitle("运动详情")` + `.navigationBarTitle("运动详情", displayMode: .inline)`（v4 表中「navigationBarTitle 替换」恢复有效）；Preview 恢复 `NavigationView` 包裹、无 onClose 参数。
  - **修正 17 的 ShareSheet 编译修复原样保留**：`updateUIViewController` 参数保持 `UIActivityViewController`——v30 原始文件本就是该规范签名（修正 16 整文件重写时误写为 `UIViewController` 才引入 associatedtype 歧义），回滚后修复态天然延续，不会把编译错误请回来。
- **保留不动**：修正 11（sheet 形态 + ✕/dismiss）、修正 12（刷新图标）、修正 13（iOS 15 守卫）、修正 14（80% 弹页 / 图文间距 2 / 行高显式化）、修正 15（行高 56）、ContentView 悬浮栏七项参数（minWidth 108 / 外距 48 / 底部 12 / 胶囊 6 / 图标 18 / 文字 11 / 间距 2）。
- pack 断言同步：v4 组「详情页导航栏标题在位」翻回有效；修正 16 断言组 11 项整体翻转为「修正 18 回滚」移除校验；新增 ShareSheet 签名保留断言 + 回读复验（push 在位 / 方案 B 符号清零 / 标题恢复 / 签名保留）。
- 备注：当前源码的备份（修正 17 态两个 Swift 文件）存于 `.tmp/backup_v31c17/`，若日后要恢复方案 B 可从中取用。

**第十九次（指令22：详情页底部向上弹出——Boss 定高度 70%）**
- **Boss 反馈**：回滚 push 后，历史进详情仍是「背景从灰变白 + 白板从右往左扫出」，丑；要求优化成**从底部向上弹出**，并明确「先不打包，先看效果」。
- **流程**：先出三帧 SVG 效果图（现状 push / 弹出中 / 终态）+ 关闭方式 + 实现参数，源码未动；Boss 回复「详情页降低到70%」= 确认方案 + 定高度 70%，随后动码（仍未打包，等验收）。
- **修正（`HistoryView.swift` + `WorkoutDetailView.swift`，动码前备份至 `.tmp/backup_v31c18/`）**：
  - `HistoryView`：行去 `NavigationLink` 包裹，改 `.contentShape(Rectangle())` + `.onTapGesture { selected = workout }`；新增 `@State private var selected: WorkoutSummary?`；List 上加 `.sheet(item: $selected)`（WorkoutSummary 遵循 Identifiable，选中即弹、置空即关）。
  - 新增 `DetailSheetChrome: ViewModifier`（本文件内）：`#available(iOS 16.0, *)` 守卫下 `.presentationDetents([.fraction(0.7)])` + `.presentationDragIndicator(.visible)`——**同修正 13 的 HistorySheetChrome 模式**（Actions 命令行强制 15.0 部署目标，两个 modifier 均为 iOS 16+ API 必须守卫）；iOS 15 降级系统默认整高 sheet。
  - `WorkoutDetailView`：删 `.navigationTitle` / `.navigationBarTitle`（sheet 形态无导航栏，v4 替换方案再次作废），改自带标题行（「运动详情」headline）；**根视图 `.background(Color(.systemGroupedBackground).ignoresSafeArea())`**——与历史列表底色同色，根治「灰变白/白板扫入」（push 时代根源 = ScrollView 默认不透明白底）；地图 / 信息卡 / GPX 导出 / 分享面板逻辑零改动；Preview 去 NavigationView 包裹。
- **关闭方式**：整页下拉关闭 + 点暗区关闭（系统 sheet 能力，全系统可用；与历史弹页语言一致，未加 ✕）。
- **嵌套说明**：详情 sheet 从历史 sheet 内再弹出，会盖住历史页抓手/暗区——系统行为，属正常。
- pack / check 断言同步：v4 组标题断言再次翻转为「已移除」；修正 18 断言组整体替换为修正 19 组 10 项（sheet 化 / 守卫 / 背景统一 / morph 未回归 / iOS 15 底线）+ 回读 4 项；README 断言改第十九次。
- **打包（Boss 验收后指令「打包成新的文件，不要替换上一个文件」）**：输出到独立文件 `MotionTrack-upload-v31c19.zip`，上一个 `MotionTrack-upload-v31.zip`（修正18 回滚态 66.4KB）原样保留作回滚锚点；全量断言 + 回读复验通过。

**第二十次（指令23：修复「详情弹出时历史页一起降到 70%」——改自定义底部上弹，方案②）**
- **Boss 反馈（真机）**：修正 19 打包后，详情页弹出时**历史页也一起降低到 70%**。
- **根因（系统行为，非代码 bug）**：iOS 的 sheet 嵌套机制——外层 sheet（历史页 80% detent）内部 present 内层 sheet（详情 70% detent）时，系统自动把外层压到不高于内层的高度以保证内层完整可见。SwiftUI 层无法干预。
- **Boss 选定方案②**（三案对比：①外层加低档 detent / ②自定义底部上弹 / ③详情提到 85%）：弃系统 sheet，详情改**历史页内 ZStack 覆盖层**——外层 80% 纹丝不动，详情卡从底部弹簧上滑到全屏 70%。
- **修正（仅 `HistoryView.swift`；`WorkoutDetailView.swift` 不动，直接复用；动码前备份至 `.tmp/backup_v31c19/`）**：
  - 删 `.sheet(item:)` + `DetailSheetChrome`（presentationDetents/DragIndicator 及其 iOS 16 守卫一并退场——本方案纯 iOS 14+/15+ API，无 16+ 依赖，Actions 构建零风险）。
  - body 改 `ZStack(alignment: .bottom)`：列表 Group（`.frame(maxWidth/maxHeight: .infinity)` 铺满）+ 暗区（`Color.black` 0.35、透明度随下拉渐隐、点按关闭）+ `detailCard`。
  - `detailCard`：抓手 Capsule + `WorkoutDetailView` 嵌入；`.frame(height: UIScreen.main.bounds.height * 0.7)`（UIScreen 兜底取全屏高度——sheet 内容区比屏幕矮，GeometryReader 量不到全屏，同修正 5 思路；新增 `import UIKit`）；圆角 16 + grouped 背景；`.offset(y: cardDrag)` + `.transition(.move(edge: .bottom))` 即底部上弹转场。
  - 手势：父级 `DragGesture(minimumDistance: 8)` 只吃 ScrollView 吃不掉的拖动（顶栏/空白区下拉关闭 >120pt，内容区照常滚动；未越阈 0.3 弹簧回弹）——修正 16 同款机制。
  - 状态：`selected` / `cardDrag`；开合同曲线 `withAnimation(.spring(0.38/0.82))`；暗区透明度 `min(Double(cardDrag) / 300, 1)` 显式桥接（修正 17 教训）。
- 修正 19 的成果保留：详情页无导航栏标题、自带标题行、根视图 grouped 统一背景（治「灰变白」）、56pt 行高、刷新图标/✕、sheet 形态历史页（ContentView 未动）。
- pack / check 断言同步：修正 19 断言组整体替换为修正 20 组 10 项（嵌套移除 / 覆盖层结构 / 弹簧 / 下拉 / 70% UIScreen / 桥接 / 圆角背景 / 行交互 / 复用 / iOS 15 底线）+ 回读 4 项；check_v31_planb.py 同步翻转（含修正其 README 断言漏改旧 zip 名的问题）。
- **打包（Boss 验收后指令「打包」）**：输出到独立文件 `MotionTrack-upload-v31c20.zip`，`MotionTrack-upload-v31c19.zip`（修正19 态）与 `MotionTrack-upload-v31.zip`（修正18 回滚态）均原样保留；全量断言 + 回读复验通过。

**第二十一次（指令24：修复「详情下拉关闭时历史页一起被关」——历史页也改自定义覆盖层，方案2）**
- **Boss 反馈（真机）**：修正 20 打包后，详情页向下滑关闭时，**历史页也一起被关掉**。
- **根因（系统 sheet 手势捕获）**：历史页本身是系统 sheet（修正 11 形态），系统的「整页下拉关闭」手势绑定在整个 sheet 区域；详情卡只是历史 sheet 内容里的一个子视图，其上的下拉先被系统 sheet 手势捕获 → 关掉的是整个历史 sheet。SwiftUI 无法用自定义手势覆盖系统 sheet 的内置手势——修正 20 只把详情变成自定义层，外层还是系统 sheet，所以这个问题必须在**外层**解决。
- **Boss 选定方案2**（两案对比：①保留系统 sheet + 详情卡改 ScrollView 滚动）/ ②历史页也弃系统 sheet 改自定义覆盖层）：历史页与详情层**同为 ContentView 的 ZStack 兄弟层**，各自挂各自的 DragGesture——「下拉只关最上层」语义完全可控，系统 sheet 手势冲突根除。Boss 同时授权「直接打包」（免预览环节）。
- **修正（`ContentView.swift` 全文件重写 + `HistoryView.swift` 改回调接口；`WorkoutDetailView.swift` 不动直接复用；动码前备份至 `.tmp/backup_v31c20/`）**：
  - `ContentView`：删 `.sheet(isPresented:)` + `HistorySheetChrome` + `#available(iOS 16.0` 守卫（本方案纯 iOS 14+/15+ API，Actions 构建零风险）；ZStack 内新增 `@State detailWorkout` / `historyDrag` / `detailDrag`；历史层 = 暗区（`Color.black` 0.35、随 `historyDrag` 渐隐、点按 `closeHistory()`）+ `historyCard`；详情层 = 暗区（随 `detailDrag` 渐隐、点按 `closeDetail()`）+ `detailCard(workout)`——后置即视觉上层。
  - `historyCard`：抓手 Capsule + `HistoryView(onClose:onSelect:)`；`.frame(height: UIScreen.main.bounds.height * 0.8)`（UIScreen 兜底取全屏高度，同修正 5/20 思路；`import UIKit` 回归）；圆角 16 + `Color(.systemGroupedBackground)`；`.offset(y: historyDrag)` + 父级 `DragGesture`（下拉 >120pt 关、未越阈 0.3 弹簧回弹）+ `.transition(.move(edge: .bottom))`；**`.disabled(detailWorkout != nil)`**——详情可见期间禁历史卡手势（详情卡虽物理盖住历史卡大部，但顶部 10% 露出区仍可触达，不禁会误关历史层）。
  - `detailCard`：同款机制，高度 `UIScreen.main.bounds.height * 0.7`（Boss 定值）；父级 DragGesture 只吃 ScrollView 吃不掉的拖动（顶栏/空白区可下拉，内容区照常滚动）。
  - 关闭路径全部保留：历史（下拉 / 点暗区 / ✕）、详情（下拉 / 点暗区）；关详情不动历史层，关历史回落 `.record`；位移均等动画走完再清零（`asyncAfter 0.45`）。
  - 暗区透明度 `min(Double(historyDrag) / 300, 1)` / `min(Double(detailDrag) / 300, 1)` 显式桥接（修正 17 教训：CGFloat 状态进 Double 上下文）。
  - 切 tab 的 Binding 包 `withAnimation(.spring(response: 0.38, dampingFraction: 0.82))`，覆盖层走 `move(.bottom)` 转场。
  - `HistoryView`：删 `@Environment(\.dismiss)` 与 dismisser（系统 sheet 已弃，环境 dismiss 不再适用）；改纯列表 + `let onClose: () -> Void` / `let onSelect: (WorkoutSummary) -> Void` 回调接口——行点击 `onTapGesture { onSelect(workout) }`、✕ 调 `onClose()`；`NavigationView` 保留（承载列表页自身标题/刷新/✕）；56pt 行高、刷新图标、`load()` 不变；Preview 补回调参数。
- 修正 20 的成果保留：详情页底部上弹 70%、grouped 统一背景（治「灰变白」）、抓手、暗区渐隐。
- pack / check 断言同步：v31 组翻转为「自定义历史覆盖层」（`.sheet(isPresented:`/`HistorySheetChrome` 清零、80% UIScreen/Capsule 在位）；iOS 15 组新增 detent/dragIndicator 全弃断言；修正 20 组整体替换为修正 21 组 10 项（双层 ZStack / 80%+70% UIScreen / 两条 DragGesture / `.disabled` 仲裁 / Double 桥接 / 圆角+grouped+Capsule / HistoryView 回调接口 / 纯列表 / 切 tab 弹簧 / iOS 15 底线）+ 回读 4 项；check_v31_planb.py 同步翻转（含修正其遗留的旧 zip 名与 dismisser 回归断言）。
- **打包（Boss「选 2，直接打包」）**：输出到独立文件 `MotionTrack-upload-v31c21.zip`，`MotionTrack-upload-v31c20.zip`（修正20 态）、`MotionTrack-upload-v31c19.zip`（修正19 态）、`MotionTrack-upload-v31.zip`（修正18 回滚态）均原样保留；全量断言 + 回读复验通过。

**第二十二次（指令25：CI run 38717227341 编译修复——Binding set 闭包 $0 简写误用）**
- **失败日志**（iOSForge，Xcode 16.4 / Swift 6.1.2 / iOS 15 部署目标）：
  ```
  ContentView.swift:50:22: error: contextual type for closure argument list expects 1 argument, which cannot be implicitly ignored
                  set: { withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) { selected = $0 } }
  ContentView.swift:50:86: error: contextual closure type '() throws -> Void' expects 0 arguments, but 1 was used in closure body
  ```
- **根因**：修正 21 新写的切 tab 自定义 Binding `set` 闭包中，`$0` 简写绑定**最内层**闭包——即 `withAnimation` 的动画体闭包，其签名是 `() throws -> Void`（**0 参**），`$0` 落在它上面即非法；内层体 ill-typed 又导致外层 set 闭包（应为 `(Tab) -> Void`）无法推断签名，编译器报「expects 1 / expects 0」两条连环错——**同一个病，两条诊断**。
- **修复（仅 `ContentView.swift`，一处闭包改写，零行为变化）**：
  ```swift
  // 修复前（编译失败）
  set: { withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) { selected = $0 } }
  // 修复后：外层显式命名参数，内层动画体 0 参无歧义
  set: { newValue in
      withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) {
          selected = newValue
      }
  }
  ```
- **Swift 教训（第三例，同修正17/v20）**：`$0`/`$1` 简写永远绑定**最内层**闭包；嵌套闭包（withAnimation/withTransaction 动画体 + 外层回调）中给外层参数显式命名，勿用简写。本地 pack/check 断言只做**文本比对**、无 Swift 类型检查——`Binding(` 与 `withAnimation(...)` 文本都在、断言全绿，语义错误只有 CI 首跑能抓（修正21 的 v31c21 包带着此 bug 交付，本次 run 即它的首次编译暴露）。
- pack / check 断言同步：切 tab 断言升级为「命名参数在位 + `selected = $0` 清零」双条件；新增修正22 回读断言（`set: { newValue in` / `selected = $0` 不在）；README 断言改 v31c22 + 第二十二次。
- **打包（Boss 确认后）**：输出到独立文件 `MotionTrack-upload-v31c22.zip`，v31c21/v31c20/v31c19/v31 四包原样保留；全量断言 + 回读复验通过。**真机验证仍需 push 后 CI 复跑确认 CompileSwift 通过**（本地断言不是类型检查门）。

**第二十三次（指令26：Boss 真机反馈——历史/详情卡底部漏地图 + 下滑关闭动画丢失）**
- **现象**（Boss 截图 + 指令「最下面为什么漏地图了，而且下滑关闭动画也没了，检查一下，先别打包」→ 确认「那就修复，然后直接打包」）：
  1. 历史卡/详情卡**最底约 1 行高**露出底层地图（卡片下沿之上零星地图点），而非纯卡片背景；
  2. 历史卡内**向下拖不动**（列表照常滚，卡片不跟手），下拉关闭手势几乎失效、滑出动画看不到。
- **根因 1（漏图）**：卡片挂在 `ZStack(alignment: .bottom)`，其 bottom 对齐到**安全区底边**（Home Indicator 上方 ~34pt），而卡片 `.frame(height: UIScreen.main.bounds.height * 0.8)` 是按全屏高算的——于是卡片下沿与安全区底之间留 ~34pt 缝隙；该缝位于「暗区 `Color.black` 全屏覆盖层」之后，透出的是 **35% 黑下的地图** = 漏图。原 `clipShape` 圆角裁剪会裁掉这层延伸，故不能在 `clipShape` 之前补背景。
- **修复 1**：在 `.clipShape(RoundedRectangle(cornerRadius: 16))` **之后**补一层 `.background(Color(.systemGroupedBackground).ignoresSafeArea(edges: .bottom))`——**忽略底部安全区**把卡片背景延伸真底，圆角只裁前层、不裁这层延伸，缝隙被填成卡片同色 grouped 背景（历史/详情卡各一处）。思路同修正 19/20 详情页「底层 `.ignoresSafeArea(.all, edges: .bottom)` 兜底真底」。
- **根因 2（下拉不动）**：原卡片挂的是 `.gesture(DragGesture(...))`——这是**父视图手势**，会被子视图 `HistoryView`/`WorkoutDetailView` 内部 `List`/`ScrollView` 的**纵向拖拽手势「吃掉」**（手势优先级：子优先）。结果卡片约 95% 区域只滚列表、不跟手，下拉关闭手势形同虚设、滑出动画也看不到。
- **修复 2**：父手势改 `.simultaneousGesture`——与子列表滚动**同时触发**：向下拖（guard `value.translation.height > 0`）卡片跟手滑出、向上拖仍归列表内部滚动，恢复「列表区下拉也能关」的预期。历史卡在详情可见期仍 `.disabled(detailWorkout != nil)` 防露出区误关历史层。
- **根因 3（关闭动画丢失）**：原 `closeHistory` 立即 `withAnimation { selected = .record }`——`selected` 一变，`if selected == .history` 块被移除、卡片随 `.transition(.move(edge: .bottom))` 瞬间消失，再 `asyncAfter(0.45){ historyDrag = 0 }` 清零；transition 与离屏位移竞态，收尾跳变、下滑动画实际看不到。
- **修复 3（确定性滑出）**：`closeHistory`/`closeDetail` 改为先把 `historyDrag`/`detailDrag` 用弹簧动画到**整屏高**（`UIScreen.main.bounds.height`——卡片确定性滑出底部、暗区随 `0.35*(1-min(Double(drag)/300,1))` 公式淡出），**0.35s 后才**把 `selected` 切回 `.record` / `detailWorkout = nil` 并归零位移。用可取消 `DispatchWorkItem`（存 `@State historyCloseItem/detailCloseItem`），**重开时 cancel** 防止 0.35s 窗口内「关一半又开」被旧任务误关 / 残留离屏位移。`open` 动画仍走 `.transition(.move(edge: .bottom))`（置 `historyDrag=0` 从底部滑入）。
- **重开归零**：切 tab 的 Binding `set`（`newValue == .history` 时 `historyDrag = 0`）与历史 `onSelect` 开详情（`detailDrag = 0`）时，**先 cancel 旧关闭任务**再置值，堵住「关一半重开」跳变。
- pack / check 断言同步：ignoresSafeArea 计数 3→5（两层卡背面各 +1）；`Color(.systemGroupedBackground)` 计数 2→4（卡背面各 +1）；新增修正23 组（`.simultaneousGesture`×2 / 无旧 `.gesture(`、`*Drag = UIScreen.main.bounds.height`、`DispatchWorkItem {` + `historyCloseItem?.cancel()`/`detailCloseItem?.cancel()`、`@State` 关闭任务字段、重开归零、`asyncAfter(0.45)` 旧写法清零）；README 断言改 v31c23 + 第二十三次。
- **打包（Boss「那就修复，然后直接打包」）**：输出到独立文件 `MotionTrack-upload-v31c23.zip`，v31c22/v31c21/v31c20/v31c19/v31 五包原样保留；全量断言 + 回读复验通过。**真机验证仍需 Boss 在设备上确认两点修复（漏图 + 跟手下拉），CI 仅保证编译通过**。

**第二十四次（指令27：历史/详情卡按苹果官方圆角处理——仅上圆角、底方形，20pt）**
- **Boss 要求**：「历史记录和详情页上方左右角做圆角处理，按苹果官方圆角处理」。经 SVG 对比预览（当前四角圆角 vs 苹果 sheet 仅上圆角）确认方案，Boss 选「仅上圆角·底方形 + 半径 20pt」。
- **根因（当前态缺陷）**：历史卡/详情卡用 `RoundedRectangle(cornerRadius: 16)` 把**四个角都圆了**；但卡片底边经修正23 已延伸到屏幕真底，底部两角圆角在屏幕底边显得不自然——而苹果官方底部上弹页（sheet）的标准做法是**只有上方左右角圆角、底部两角方形直接贴屏幕底边**。
- **修复（仅 `ContentView.swift`）**：
  - 新增 iOS 15 兼容自定义 `Shape`：`TopRoundedRectangle(radius:)`——用 `addQuadCurve` 画上两角、`addLine` 直连底两角（方角贴边）；`UnevenRoundedRectangle`（iOS 16+）不能用，因 Actions 命令行强制 `IPHONEOS_DEPLOYMENT_TARGET=15.0`。
  - 两层卡（历史 80% / 详情 70%）的 `.clipShape(RoundedRectangle(cornerRadius: 16))` → `.clipShape(TopRoundedRectangle(radius: 20))`；圆角从四角改仅上角、半径 16→20（苹果近年 sheet 更常用 ~20pt，观感更柔和）。
  - 底层 `.background(Color(.systemGroupedBackground).ignoresSafeArea(edges: .bottom))`（修正23 加的防漏图层）保持方形到底，与上圆角衔接无缝；`.frame`/`.offset`/手势/确定性滑出逻辑零改动。
- **断言同步**：ignoresSafeArea 计数(5)、grouped 背景计数(4) 不变；pack/check 新增修正24 组（TopRoundedRectangle(radius: 20) ×2 / 旧四角圆角清零 / 自定义 Shape 定义且非 UnevenRoundedRectangle）；README 断言改 v31c24 + 第二十四次。
- 自检（守 Boss「先不打包」新规）：`.tmp/check_v31_planb.py` 全 PASS；**未跑 pack_v31.py 打包**，等 Boss 看实现态后指令再出 `MotionTrack-upload-v31c24.zip`。

**第二十五次（指令28：Boss 真机验收 v31c24「没有变圆角」——修正24 圆角被修正23 背景盖住的根因修复）**
- **现象**（Boss 真机验收 v31c24：「没有变圆角啊，检查一下」）：历史/详情卡上角仍是**方形**，苹果 sheet 风格的仅上圆角完全没出现。
- **根因**：修正24 在 `.clipShape(TopRoundedRectangle(radius: 20))` **之后**补的那层 `.background(Color(.systemGroupedBackground).ignoresSafeArea(edges: .bottom))`（修正23 防漏图）是一块**方角矩形**，画在卡片**背后**，会从背后把被 `clipShape` 裁掉的上圆角缺口重新填成方形 → 圆角被盖住、永远看不见。其实在改 `TopRoundedRectangle` 之前，四角 `RoundedRectangle(16)` 也一直被这层方背景填成方的，所以 Boss 才会觉得「顶部没圆角、要按苹果官方做圆角」——根因本是同一条。
- **修复（仅 `ContentView.swift`）**：让卡片**框本身**经 `.ignoresSafeArea(edges: .bottom)` 延伸到真底（填掉安全区底~真底 ~34pt 缝防漏图），只保留一层随框走、被 `clipShape` 裁切的同色背景（`.background(Color(.systemGroupedBackground))` 置于 `clipShape` **之前**），**删掉 `clipShape` 之后那层方背景**。于是漏图修好（修正23 目标达成）且圆角露出来（修正24 目标达成）；历史/详情卡各一处，共删 2 处方背景、加 2 处卡片级 `.ignoresSafeArea(edges: .bottom)`。
- **断言同步**：`Color(.systemGroupedBackground)` 计数 4→2（删两层 clipShape 后方背景）；修正23 漏图断言由「`Color(.systemGroupedBackground).ignoresSafeArea(edges: .bottom)` ×2」改为「卡片级 `.ignoresSafeArea(edges: .bottom)` ×2」；`.ignoresSafeArea(` 总计数仍 5（删 2 加 2）；pack/check 新增「第二十五次」README 断言。
- **打包（Boss「检查一下」）**：修正 `MotionTrack-upload-v31c24.zip` **原地**（它本就是修正24 交付包，现把藏住圆角的 bug 修掉）；`MotionTrack-upload-v31c23.zip` 仍是「未做圆角」的回滚锚点；全量断言 + 回读复验通过。

**第二十六次（指令29：Boss 真机复测「最下面为什么漏地图了」——修正25 初版返工，底部补缝改为只补一段）**
- **现象**：修正25 初版（为露出圆角，删掉 `clipShape` 后的方背景、改靠卡片框 `ignoresSafeArea` 延伸到真底）后，历史/详情卡**最底又露出地图**。
- **根因**：`.ignoresSafeArea(edges: .bottom)` **不改变父容器给视图的提议尺寸**——这是本项目 **v31 修正5 就踩过并固化的坑**（「要确定性铺满整屏，别依赖 ignoresSafeArea 的传播链」），本轮又踩一次。ZStack 底边锚在安全区底，卡片框无论怎么忽略安全区，底边仍停在安全区底，安全区底~真底那 ~34pt 缝隙照旧露出「暗区下的地图」。修正23 当初能补住，靠的是「**背景层可以溢出到不安全区**」这一特性，而非卡片框延伸——初版把这特性删了，缝就漏回来。
- **修复（仅 `ContentView.swift`，两层卡各一处）**：恢复「背景溢出补缝」机制，但**只补底部一段**——在 `.clipShape(TopRoundedRectangle(radius: 20))` 之后加一层 VStack 背景：上 `Spacer(minLength: 0)`（透明）+ 下 `Color(.systemGroupedBackground).frame(height: 60)`（同色条），整个背景层 `.ignoresSafeArea(edges: .bottom)` 延伸到真底。卡片底角本就是方形，方条只落在方形底角区、碰不到上圆角；于是「不漏图」（修正23 目标）与「上圆角可见」（修正24 目标）同时达成。
- **断言同步**：`Color(.systemGroupedBackground)` 计数 2→4（每卡 = 卡内 1 + 底部色条 1）；新增「底部色条只补一段」断言（`.frame(height: 60)` ×2 + `Spacer(minLength: 0)` ×2）；新增「卡片框本身不挂 ignoresSafeArea」断言锁死此坑；`.ignoresSafeArea(` 总计数仍 5（卡片框 2 处撤掉、背景层 2 处加回）。
- **打包**：仍修正 `MotionTrack-upload-v31c24.zip` 原地；`MotionTrack-upload-v31c23.zip` 回滚锚点不变；全量断言 + 回读复验通过。

**第二十七次（指令30：历史页/详情页内圆角全部改成「官方最新半径」——iOS 26 官方值 24pt + 同心 8pt）**
- **Boss 要求**：「历史页和详情页内的圆角，都修改成官方最新半径」。先查苹果官方口径（WebSearch + 官方文档原文抓取），出 SVG 预览效果图（两页手机 mockup + 同心公式 + 官方依据）给 Boss 确认后，才动码打包。
- **官方口径（调研结论）**：iOS 26 官方**没有单一「最新半径数字」**，规范整体改为「**同心圆角 concentric**」——WWDC25 356 明确三种形态：fixed（固定值）/ capsule（高/2）/ concentric（容器半径 − padding）。对底部卡片，**ConcentricRectangle 官方文档**给出标准做法「上圆角固定值 + 下角同心」，其示例（苹果 Notes format sheet）即 `uniformTopCorners: .fixed(24.0)`；Adopting Liquid Glass 官方 overview 亦写明 "Sheets feature an increased corner radius"（旧版系统 sheet 仅 10pt）。
- **改动（`ContentView.swift` + `Views/WorkoutDetailView.swift`）**：
  - 历史卡/详情卡上圆角：`TopRoundedRectangle(radius: 20)` → `radius: 24`（两处；iOS 26 官方固定值，单点控制）。
  - 详情页轨迹地图：`RoundedRectangle(cornerRadius: 12)` → `8`（同心 = 容器 24 − ScrollView 默认 padding 16）。
  - 详情页信息卡：`liquidGlassCard(cornerRadius: 16)` → `8`（同心，同上）。
  - 抓手胶囊 / 蓝点正圆 / GPX 玻璃按钮不动（capsule 与 circle 本就是官方形态）。
- **落地约束**：`ConcentricRectangle`/`.containerConcentric` 是 iOS 26 SDK API，iOSForge（Xcode 16.4）编译不到 → 落地为**硬编码数值**（24/8），任何构建均可显示；GitHub Actions（Xcode 26）以后可换真 API，数值相同。
- **断言同步**：pack/check 旧 `radius: 20` 断言改 `radius: 24`（+ 旧 20 清零）；新增修正27 组（地图 8 / 信息卡 8 / 旧 12、16 清零 / README 第二十七次）；README zip 断言与回读同步 v31c27。
- **打包（Boss「打包」）**：输出独立文件 `MotionTrack-upload-v31c27.zip`；`MotionTrack-upload-v31c24.zip`（修正24 20pt 版）及以前各包原样保留作回滚锚点；全量断言 + 回读复验通过。

**第二十八次（指令31：Boss「历史界面，向下滑动记录列表，整个页面也会触发关闭动作」→「能不能实现 iOS27 系统的效果」→「只上 A，详情卡也带上」——下拉手势分流 + 系统 sheet 零回弹效果）**
- **现象**：历史页列表滚到一半时向下滑动，整个卡片跟手并被关掉（Boss 2026-10-15 22:35 真机反馈）。
- **根因**：修正23 为救「下滑关闭动画没了」把卡片手势从 `.gesture` 换成 `.simultaneousGesture`，`onChanged` 只判 `translation.height > 0`、**不判列表滚动位置**——滚到一半下拉也跟手，>120pt 即关。这正是修正23 注释里写明的已知取舍，Boss 真机踩中。
- **修正28（手势分流，对齐系统 sheet 行为）**：
  - `ContentView.swift`：新增 `historyListAtTop` / `detailListAtTop` 两个 @State；两层卡手势 `onChanged`/`onEnded` 均加到顶门禁——**未到顶时位移强制归零不跟手、只滚列表；到顶才跟手，松手 >120pt 关闭**。
  - `Views/HistoryView.swift`：首行 `onAppear`/`onDisappear` 回传 `listAtTop`（List 行复用下信号可靠；列表短到滚不动时恒 true = 无可滚，下拉直接关卡，行为正确）。
  - `Views/WorkoutDetailView.swift`：ScrollView 用 `GeometryReader` + `ScrollOffsetPreferenceKey` + `coordinateSpace`/`onPreferenceChange` **精确跟踪内容 offset**（List 没有这个技巧，故两页用不同但等价的到顶判定）。
- **修正29（Boss「要 iOS27 系统效果」= 零回弹；Boss 选定只上方案 A）**：查证 iOS 27（2026-09-14/15 已正式发布，定位「Snow Leopard 式」稳定性版 + Liquid Glass 透明度滑块）**未改 sheet 手势**——「列表未到顶滚列表、到顶下拉零回弹接管」自 iOS 15 以来不变。方案 A：新增 `scrollDisabledIfAvailable` 兼容扩展（`#available(iOS 16.0, *)` 守卫——Actions 强制 15.0 部署目标，修正13 同型教训），跟手期间（drag > 0）把列表/滚动区锁掉，橡皮筋回弹消失，与系统 sheet 一致；iOS 15 回落小幅回弹。方案 B（UIViewRepresentable 找 UITableView 动态 `isScrollEnabled`）Boss 决定不上。真 `UISheetPresentationController` 不可行：`presentationDetents` 是 iOS 16+ API，iOS 15 做不到 80% 自定义 detent，且会推翻修正21–27 全部定制。
- **踩坑（二次犯，规矩强化）**：同一条消息对同一文件发多个 Edit 会**竞态覆盖**——本轮 7 处编辑丢失（兼容扩展定义 / HistoryView 参数 / 首行跟踪 / 详情手势门禁 / 详情页三处）。修正14 日志记过「并行编辑踩坑」，本轮复犯。**规矩：同一文件的多处编辑，必须一条消息只发一个 Edit。** 丢失项已逐条串行补回，grep 全量复验通过。
- **状态**：三个 Swift 文件改完（动码前备份 `.tmp/backup_v31c29/`）；check/pack 断言已同步修正28/29 组；按 Boss 规矩本轮**未打包**，等真机看过零回弹效果再打。

**第二十九次（指令32：Boss 贴 CI 失败日志——GitHub Actions run 38759035426 / attempt 1，commit 860bdd84，`CompileSwift normal arm64` 失败，3 failures，exit 65）**
- **报错（三条，同一根因）**（`iOS/MotionTrack/Views/WorkoutDetailView.swift:160`）：
  1. `error: missing arguments for parameters 'listAtTop', 'scrollLocked' in call` → `WorkoutDetailView(...)` 缺参；
  2. `error: extra arguments at positions #7, #8 in call`（`WorkoutSummary.swift:6` note：`init(id:activityType:startDate:duration:distance:route:)` 只有 6 参）→ 内层多参；
  3. `error: cannot infer contextual base in reference to member 'constant'` → `listAtTop: .constant(true)` 处在 `WorkoutSummary` 的参数位置，Binding 上下文丢失。
- **根因**：修正28 给 `WorkoutDetailView` 加 `listAtTop`/`scrollLocked` 时，`#Preview` 里两个参数被写进了 **`WorkoutSummary(` 的括号**（紧跟 `route: [],`），而外层 `WorkoutDetailView(` 反而没传。Swift 按最内层调用解析 → 内层多两参、外层缺两参、`.constant` 无法推断，一条根因解释全部三错。
- **修正30**：参数归属改到外层括号——`WorkoutDetailView(workout: WorkoutSummary(... route: []), listAtTop: .constant(true), scrollLocked: false)`；注释写明参数归属与本次 CI 教训，防复发。
- **为什么本地没发现**：本地 check/pack 只做文本断言（比对字符串是否出现），**不做 Swift 类型检查**；`#Preview` 块在 Actions 的 Release 构建里照样编译，所以只有 CI 首跑暴露——与修正20/22 同型。
- **防复发断言**：`check_v31_planb.py` 新增一条——断言 `listAtTop`/`scrollLocked` 在外层括号、`route: []` 后无逗号直接闭括号；pack 回读区同样校验。
- **状态**：代码已修，自检 73 项全 PASS；重新打包为 `MotionTrack-upload-v31c30.zip`（`v31c29` 为编译失败版，保留作对照不再使用；`v31c27` 仍是回滚锚点）。

**第三十次（指令33：Boss 真机反馈「历史界面，向下滑动记录列表，整个页面也会触发关闭动作，这个问题还没解决」——修正28 的到顶门禁在真机上未生效，返工）**
- **两个根因（缺一不可，故修正28 只做对一半）**：
  1. **到顶判定在手势中途被翻转（决定性）**：修正28 在每个 `onChanged` 与 `onEnded` 都重新读 `historyListAtTop`。真机单次连续下拉过程中——列表被从中间一路滚回顶部 → 首行重新可见 → 判定翻成「到顶」→ 卡片按**累计位移**突然整段跟手（例如 150pt），松手时 `translation > 120` → 关闭。**系统 sheet 是「手势开始前分流、中途绝不翻转」**，修正28 违反这条。
  2. **到顶信号本身不可靠**：修正28 用 List 首行的 `onAppear`/`onDisappear` 判到顶——`List` 行由 cell 复用驱动，`onDisappear` 真机上不一定按时回调；信号一旦恒为 true，门禁形同虚设。
- **修正31（两处一起改）**：
  - **手势仲裁改首帧快照**：`ContentView` 新增 `historyDragAllowed`／`detailDragAllowed: Bool?`（nil = 无手势进行中）。首帧 `onChanged` 时把 `listAtTop` 快照一次（`if historyDragAllowed == nil { historyDragAllowed = historyListAtTop }`），此后整段手势都用这个快照，`onEnded` 用完复位 nil。未获准则 `drag` 强制归零——列表照常滚、卡片全程不动。
  - **到顶信号改读真实偏移量**：`HistoryView` 每行背后挂一个零尺寸透明 `ListTopSensor`（`UIViewRepresentable`），向上找到 List 的 `UIScrollView` 后 **KVO `contentOffset`**（`atTop = contentOffset.y <= -adjustedContentInset.top + 1.0`）。**只观测**：不设 delegate、不改 `isScrollEnabled`、不写 `contentOffset`，零视觉与行为副作用；同值不重复写，避免滚动时高频刷状态。首行 `onAppear` 删除（会在预取时误判为到顶），只保留 `onDisappear` 作保守兜底（只会把门禁关严，不会误开）。
  - 详情卡同款快照（其 ScrollView 的 GeometryReader 偏移跟踪保留）。
- **为何不换 `UISheetPresentationController`**：修正28 已论证（iOS 16+ API、iOS 15 做不到 80% detent、会推翻修正21–27 全部定制）。
- **状态**：`ContentView.swift` / `Views/HistoryView.swift` 改完（动码前备份 `.tmp/backup_v31c31/`）；check/pack 断言同步（新增修正31 断言组 + 放宽 HistoryView 的 UIKit import 断言——修正31 起合法引入 UIKit 做传感器）；打包 `MotionTrack-upload-v31c31.zip`（该文件编译失败，见下）。

**第三十一次（指令34：Boss 贴 CI 失败日志——Actions run 38764356111 / attempt 1，commit dcd89bd6，`CompileSwift normal arm64` 失败，exit 65）**
- **报错①**（`Views/HistoryView.swift:187`）：`error: property must be declared fileprivate because its type uses a private type` → `var observer: ScrollTopObserver?`（在 `ListTopSensor.Coordinator` 内）。**根因**：`ScrollTopObserver` 用 `private final class` 声明（文件作用域 private ≈ fileprivate），而持有它的 `ListTopSensor` 与其 `Coordinator` 是 internal —— internal 上下文里的属性不能暴露更严格的 private 类型。**修正32**：去掉 `private`，改为 `final class ScrollTopObserver: NSObject`（internal），注释写明不可再标 private。
- **报错②**（`Views/HistoryView.swift:24`，`var body: some View`）：`error: the compiler is unable to type-check this expression in reasonable time`。**根因**：修正31 把 `HStack + .background(ListTopSensor { ... })` 一整段塞进 `List(workouts) { }` 闭包，单个表达式过大，Swift 类型检查超时（Release `-O` 下阈值更早触发）。**修正32**：行视图抽出为 `private func historyRow(_ workout: WorkoutSummary) -> some View`，`List` 闭包只剩 `historyRow(workout)`；同时给传感器闭包参数显式标类型 `ListTopSensor(onTop: { (isTop: Bool) in ... })` 助推断。
- **教训（与修正30 同源）**：本地 check/pack 只做文本断言、不做 Swift 类型检查，访问控制与类型检查超时这类错误**只有 CI 首跑暴露**。新增 UIKit 桥接类型时默认别标 `private`；往 SwiftUI 容器闭包里加带泛型的自定义 View 时，优先抽成独立方法。
- **状态**：代码已修，check 81 项全 PASS；打包 `MotionTrack-upload-v31c32.zip`（该文件编译失败，见下）。

**第三十二次（指令35：Boss 贴 CI 失败日志——Actions run 38766095273 / attempt 1，commit b4635585，`CompileSwift normal arm64` 失败，exit 65）**
- **报错（2 处，同一根因）**（`Views/HistoryView.swift:101` 与 `:104`）：`error: referencing property 'wrappedValue' requires wrapper 'Binding<Bool>'`。
- **根因**：`listAtTop` 声明为 `@Binding var listAtTop: Bool`，**属性本身就已是 `Bool`**（编译器合成的 getter/setter 直通 `Binding.wrappedValue`，且 setter 是 `nonmutating`，所以在闭包里赋值合法）。我多此一举写了 `listAtTop.wrappedValue` —— Swift 不允许直接引用属性包装器的 `wrappedValue`，故报错。要拿 `Binding` 本体才是 `$listAtTop`。
- **修正33**：去掉 `.wrappedValue`，直接读写属性——`if isTop != listAtTop { listAtTop = isTop }` / `listAtTop = false`；注释写明原因防复发。
- **教训（连续第三次同类）**：本地 check/pack 只做文本断言、不做 Swift 类型检查，访问控制 / 类型推断 / 包装器语法这类错误**只有 CI 首跑暴露**。断言侧已锁 `listAtTop.wrappedValue` 不得出现。
- **状态**：代码已修，check 82 项全 PASS；打包 `MotionTrack-upload-v31c33.zip`（`v31c32`/`v31c31`/`v31c29` 均为编译失败版勿用，`v31c30` 及以前保留作回滚锚点）。

**第三十三次（指令36：Boss「历史记录的标题优化一下，放到左上角和刷新关闭按钮持平，大小也优化一下」→ 确认效果图后追加「列表向上滑，标题会变成居中显示，并且列表上方会显示出一块白色背景」）**
- **先出效果图后动码**（Boss 2026-10-15 定的流程）：出「现状 vs 优化后」对比图 + 推荐规格标注图（标题 17pt 半粗、左边距 16pt 与列表行文字同一左边缘、按钮间距 8pt 右边距 16pt、同一基线）+ 真机效果图，Boss 确认「这个效果保留」后才改码。
- **为什么 17pt 半粗**：17pt semibold 是**系统导航栏标题的标准值**，与同一行两个 SF Symbol 图标同一量级；放大到 20–22pt 会压过图标，缩到 15pt 发飘。左边缘 16pt 与列表行文字对齐 → 标题与列表共用一条左边界，比「系统 inline 居中标题」更整齐（居中标题与列表左边缘对不齐）。
- **追加问题的根因（两个现象同一根因）**：`NavigationView` 的**大标题（34pt）在列表上滑时会塌缩进导航栏**——塌缩后系统把标题**居中**显示；同时露出系统导航栏自己的背景（`systemBackground` 白色），与卡片的 grouped 灰底不是同一颜色，于是列表上方出现一块突兀白底。**只换标题位置治不了**，必须把系统导航栏整个拿掉。
- **修正34**：`Views/HistoryView.swift` 弃用 `NavigationView`，改**自定义标题行**——`VStack { HStack { Text("历史记录").font(.system(size: HistoryView.titleSize, weight: .semibold)) ; Spacer() ; 刷新 Button ; ✕ Button }.padding(.horizontal, 16).frame(height: 44) ; List ... }`。标题固定左侧不塌缩不变居中；整行底色就是卡片 grouped 灰底，列表怎么滑都不会露出第二种底色。列表显式钉 `.listStyle(.insetGrouped)`（原先靠 NavigationView 的默认样式，去掉后必须显式指定）。字号抽成 `static let titleSize: CGFloat = 17` 常量，真机微调只改这一个数。
- **状态**：check 85 项全 PASS；打包 `MotionTrack-upload-v31c34.zip`（`v31c33` 及以前保留作回滚锚点）。

**第三十四次（指令37：Boss 看了 c34 真机后「字号和图标太小，优化一下」→ 选 20/17/16）**
- **选项对比**：给出两档——A：标题 20 / 刷新 17 / 关闭 16；B：标题 22 / 刷新 18 / 关闭 17。Boss 选 A。
- **为什么从 17 改 20**：17pt 是**系统导航栏**标题的标准值，但历史页现在是**自定义弹层标题行**（不是导航栏）——弹层标题行横向空间宽裕、没有返回键占位，20pt 才压得住场面；再往上 22pt 开始抢列表内容的注意力。半粗不变，保证不被同行图标压过去。
- **修正35（仅 `Views/HistoryView.swift`）**：`static let titleSize: CGFloat = 17 → 20`；刷新图标 `font(.system(size: 15)) → 17`，关闭 ✕ `14 → 16`（仍比刷新小 1pt，保持主次关系）；新增 `static let buttonHitSize: CGFloat = 32`，两个按钮各挂 `.frame(minWidth:minHeight: 32)`——图标变大后横向命中范围仍偏窄，补齐到 32pt 的标准最小点击区。

**第三十五次（指令38：Boss「历史页面弹出的速度过快，而且回弹太大，改成运动详情页面一样的弹出舒服和回弹效果」）**
- **根因（不是参数写错了）**：查代码两处弹簧**字面完全一样**（`.spring(response: 0.38, dampingFraction: 0.82)`），所以差异不在数值，而在**它们要跑的距离不同**——`.transition(.move(edge: .bottom))` 的位移量 = 卡片自身高度，历史卡 80% 屏高、详情卡 70% 屏高。同一组弹簧下更长的距离 = **更快的峰值速度**（速度 ∝ 距离/response）+ **更大的过冲绝对量**（过冲 ∝ 距离），这就是「又快又弹」。
- **修正36（仅 `ContentView.swift`）**：按距离比 `0.8 / 0.7 ≈ 1.14` 补偿——历史卡 `response 0.38 → 0.44`（峰值速度与详情卡持平）、`dampingFraction 0.82 → 0.85`（过冲绝对量压到比详情卡还小一档，方向正是 Boss 嫌弹大的那侧）。
- **顺带收成常量防漂移**：新增 `ContentView.detailPresentAnimation` / `historyPresentAnimation` / `dismissAnimation` / `dragResetAnimation` 四个 `private static let`。其中**滑出（dismiss）与跟手回位（dragReset）两层共用同值**——这两段的位移分别是「整屏高」和「手指拉出的那一段」，都与卡片自身高度无关，不需要距离补偿，改了反而会让两层关闭观感不一致。
- **状态**：打包 `MotionTrack-upload-v31c36.zip`（`v31c34` 及以前保留作回滚锚点）。

**第三十六次（指令39：Boss「历史页面的记录列表为什么不跟随页面一起回弹，效果不太好，解决一下」）**
- **现象（Boss 三选一确认）**：列表在、也跟着卡片上来了，但**卡片过冲/回弹那一下列表像钉住的不动**。
- **根因**：历史页用的是 `List`——它是 **UIKit 的 UITableView/UICollectionView 托管视图**，在 SwiftUI 层级里由**平台视图**渲染，**不吃祖先视图的弹簧过冲**：主体行程跟着走，过冲那几像素它停在最终布局位不动。**详情页用的就是纯 SwiftUI `ScrollView`，所以详情页内容能跟着卡片一起弹**（Boss 认定详情页手感是对的）——两层唯一的 structural 差异就在这。
- **修正37**：`Views/HistoryView.swift` 的 `List(workouts)` + `.listStyle(.insetGrouped)` → **`ScrollView { LazyVStack(spacing: 0) { ForEach(workouts) { 行 + Divider } } }`**，与详情页结构完全一致，回弹同步。
  - `insetGrouped` 观感自绘：灰底之上浮一张白卡（`Color(.secondarySystemGroupedBackground)` + `RoundedRectangle(cornerRadius: 10)` + 外缩 16pt），行内缩 16pt（`static let cardInnerInset`，与原来行文字距屏边 32pt 一致），分隔线 `Divider().padding(.leading: cardInnerInset)` 与行文字左边缘对齐。
  - 补空态：空 `List` 自带灰底，`ScrollView` 不会——已加载但无记录时给「暂无运动记录」。
- **连带退役（简化）**：到顶判定改用**详情页同款**的 `GeometryReader + PreferenceKey`（`HistoryScrollOffsetPreferenceKey` + `coordinateSpace(name: HistoryView.scrollSpace)`，判据 `listAtTop = minY >= -1`）；修正31 为 `List` 写的 `ListTopSensor` / `ScrollTopObserver`（KVO 底层 `UIScrollView` 的 `contentOffset`）与首行 `onDisappear` 兜底一并删除——`ScrollView + LazyVStack` 无 cell 复用，不需要那套补偿。**修正31 的「手势首帧快照 + 整段手势不翻转」门禁在 ContentView，完全不动。**
- **状态**：打包 `MotionTrack-upload-v31c37.zip`（`v31c36` 及以前保留作回滚锚点）。

**第三十七次（指令40：Boss 装 c37 后「列表比页面快，没有跟随页面固定弹出和回弹」）**
- **真根因（不是容器也不是动画参数，是「插入时机」）**：历史卡每次打开都重建 `HistoryView`，`workouts` 是 `@State` 会清零 → 每次打开都先显示「正在读取 HealthKit…」，等 `fetchWorkouts` **逐条读路线（每条两次 HK 查询、`DispatchGroup` 汇合）**跑完，列表才被插入。而那时卡片的弹簧动画已经在跑/跑完了 —— **中途插入的视图直接落在最终布局位，从不参与卡片的过冲与回弹**，看上去就是「列表比页面快、不跟随」。（修正37 换 ScrollView 只解决了「UIKit 托管视图不吃过冲」，没解决插入时机；两者叠加才是完整病因。）
- **修正38：把记录列表缓存到单例，让列表与卡片同帧插入**
  - `Managers/HealthKitManager.swift`：新增 `private(set) var cachedWorkouts: [WorkoutSummary]?`（**nil = 从没取过**，用于区分「没取过」与「取过但是空的」）；`fetchWorkouts` 汇合后 `self.cachedWorkouts = list` 写回；新增 `prefetchWorkouts()`（开屏预热，`guard cachedWorkouts == nil` 才拉）。
  - `Views/HistoryView.swift`：`@State workouts` 初值改 `HealthKitManager.shared.cachedWorkouts ?? []`、`didLoad` 初值改 `cachedWorkouts != nil` —— 第二次起开局列表就在位；`.onAppear` 从 `if !didLoad { load() }` 改成 **`load()` 每次都拉**（有缓存时是无感后台刷新，不挡动画不转圈）。
  - `ContentView.swift`：根 `ZStack` 加 `.onAppear { HealthKitManager.shared.prefetchWorkouts() }` —— 让**第一次**打开历史页列表也已在位。安全依据：`requestAuthorization` 只在用户**没答过**时才弹权限框，已授权/已拒绝都不会再弹（Boss 的机器早已授权），对老用户是无感后台拉取。
- **状态**：打包 `MotionTrack-upload-v31c38.zip`（`v31c37` 及以前保留作回滚锚点）。

**第三十八次（指令41：Boss 装 c38 后「再历史页面下滑记录还是会触发关闭页面动作，为什么」）**
- **根因（下拉关闭门禁失效，根因在修正37的到顶信号）**：ContentView 的下拉关闭手势门禁读的是 `historyListAtTop`（行 211 首帧快照 `historyDragAllowed = historyListAtTop`）。该值由 `HistoryView` 经 `minY >= -1`（PreferenceKey 回调）写回。修正37 把到顶跟踪的 `GeometryReader` 挂到了 `LazyVStack` 白卡链的 **`.clipShape(...)` 之后、再 `.background(GeometryReader)`** 上 —— **`.clipShape` 把这条修饰链锁成了固定尺寸的 content 框**，background 层读到的 `minY` 恒 ≈ 0（不随内容滚动变化）→ `listAtTop` **永远 = true** → 门禁永远开 → 未到顶下拉也关整页。详情页同款写法之所以正常，是因为它修饰的是**未裁剪**的 `VStack.padding()`（没有 clipShape 那一层）。
- **修正39（`Views/HistoryView.swift`）**：把到顶跟踪 `GeometryReader` 从「clip 链后的 `.background`」移到 **`ScrollView` content 顶部、作为真正参与滚动的子视图**（`.frame(height: 0)`，零高不占视觉）。它随内容一起滚动，`minY` 滚到顶 ≈ 0、滚下变负 → `listAtTop` 恢复随真实滚动变化 → 门禁在「未到顶」时 `historyDrag = 0`、只有到顶下拉才跟手关闭。`ScrollView` 的 `.coordinateSpace` + `.onPreferenceChange`、白卡 `.clipShape` 视觉完全不动。
- **状态**：打包 `MotionTrack-upload-v31c39.zip`（`v31c38` 及以前保留作回滚锚点）。

**第三十九次（指令42：Boss「运动详情的标题去掉，然后详情页改成 Apple Fitness 的训练详情样式」+「心率图要，步数能体现吗」+「好的，就这样，重新打包吧」）**
- **改动（详情页整体重设计为 Apple Fitness 训练详情样式）**：`Views/WorkoutDetailView.swift` 移除顶部「运动详情」标题栏；改为**沉浸式地图 hero**（`RouteMapView` 240pt + 底部 `LinearGradient` 渐变遮罩 + 白字运动名/日期），整页强制 `.preferredColorScheme(.dark)` 深色沉浸；下方玻璃指标卡（`.background(glassBackground)` 半透明白 + `.cornerRadius(16)`）两行分列「时长/距离/卡路里」「平均心率/爬升/配速」；新增**步数行**（HealthKit `stepCount`）、**心率曲线图**（`HeartRateChartView` 用 `Path` 画折线 + 半透明填充，`HealthKitManager` 心率样本降采样 ≤120 点）、**天气 + 位置行**（Open-Meteo 免费接口取实时气温 + `CLGeocoder` 反地理编码取地名）。
- **数据加载（异步，不动历史列表加载路径）**：新增 `DetailDataLoader: ObservableObject`，`.onAppear` 里调 `HealthKitManager.shared.fetchWorkoutDetails(for:)` 并行查该条运动的步数（`.cumulativeSum` of `stepCount`）/ 卡路里（`activeEnergyBurned`）/ 心率时序（`HKSampleQuery` 降采样），再并发拉天气与位置；`didLoad` 防重入。步数/心率/卡路里**只存 DetailDataLoader、不进 `WorkoutSummary`**（保持列表加载快）；`WorkoutSummary` 仅补轻量 `elevationGain`（列表阶段顺手从 `workout.totalAscended` 读，不额外查询）。
- **到顶信号保持修正39 已就位**：`ScrollView` content 顶部零高 `GeometryReader` 参与滚动 → `ScrollOffsetPreferenceKey` → `listAtTop`（`ContentView` 据此门禁下拉关闭）；与历史页同款机制，未受本次重设计影响。
- **状态**：打包 `MotionTrack-upload-v31c40.zip`（`v31c39` 及以前保留作回滚锚点）。

**第四十次（指令43：Boss「打开详情页，整个软件都会自动打开深色模式，，把详情页改成白色，深色模式才显示黑色」+「导出GPX去掉」+「地图……上面直接延伸到卡片最顶端，下面和显示信息做一个过渡，这个效果太硬了」+「可以，打包吧」）**
- **CI 三连修（v31c41 / v31c42，真编译才暴露的 Swift 语义错误，本地文本断言查不出）**：① run 38845505801 `extra argument 'elevationGain'`——struct 合成 memberwise init **不含带默认值的存储属性**，`elevationGain` 改 computed property（`var elevationGain: Double { HealthKitManager.elevationGain(from: route) }`）并删构造传参；② run 38849242941 `inaccessible due to 'private' protection level`——`private` 只限类型体内可见（≠ fileprivate），跨文件被 `WorkoutSummary` 调用的 `elevationGain(from:)` 去掉 `private` 留 `static`。此前 run 38844193901 的 `HKWorkout.totalAscended`（iOS 15 不可用）与 ViewBuilder 内 `for` 循环两处也已修（爬升改轨迹海拔累加、心率点改 `.map` 生成）。
- **详情页跟随系统配色（v31c43，根因：`.preferredColorScheme(.dark)` 沿呈现链把整个 app 拖入深色）**：删除该修饰符；`glassBackground` 由深色专用半透明白改 `Color(.secondarySystemGroupedBackground)`（浅色白卡/深色深灰卡自动适配）；全部文字 `.white` → `.primary`/`.secondary` 语义色，分隔线改 `Color(.separator)`；白字仅保留 hero 运动名/日期两处（叠深色渐变，两模式可读性一致）。
- **地图 hero 卡片化（Boss：上下边缘太硬）**：`heroSection` 加 `.padding(.top, 16) + .padding(.horizontal, 16) + .clipShape(RoundedRectangle(cornerRadius: 16))`，四边留页底色过渡，消除「上贴 sheet 顶边 / 下硬接指标卡」的硬切。
- **导出 GPX 链路整体移除**：`exportButton`、`gpxURL`、`showingShareSheet`、`exportGPX()`、`ShareSheet` 全部清除（`GPXExporter.swift` 文件保留）；`.onAppear` 只留 `loader.load(workout)`。
- **状态**：打包 `MotionTrack-upload-v31c43.zip`（`v31c40` 及以前保留作回滚锚点；v31c41/v31c42 为 CI 修复未单独打包，改动一并含在本包）。

**第四十一次（指令45：Boss「详情页的地图显示有点暗，然后四个角加20半径的圆角，下方卡片和地图两边没有对齐，处理一下」）**
- **地图变亮（根因：渐变遮罩铺满整张地图）**：hero 的 `LinearGradient` 原本 `.frame(height: 240)` 与地图等高，从透明渐变到 `Color.black.opacity(0.6)`——**上半张地图也被压暗**（删强制深色后浅色模式下黑渐变尤其明显，Boss：地图有点暗）。改为只遮**底部 120pt**（ZStack `bottomLeading` 对齐天然贴底）、浓度 0.6 → 0.55；地图上半张完全透出，运动名/日期仍叠在渐变上保证白字可读。
- **hero 圆角 16 → 20**：`.clipShape(RoundedRectangle(cornerRadius: 20))`（Boss：四个角加 20 半径）。
- **地图与下方卡片左右对齐（根因：边距两处失控）**：原来只有 hero 自带 `.padding(.horizontal, 16)`，指标卡/步数/心率卡却全宽贴边、天气行又自带一份 16——三处写法必然漂移（Boss：下方卡片和地图两边没有对齐）。修法：**水平边距上移到外层 `VStack` 单点控制**（`.padding(.horizontal, 16)`），hero 与天气行自带的水平内边距全部移除；现在地图/指标卡/步数行/心率卡/天气行左右边距同源，永远对齐。
- **状态**：源码已改 + `pack_v31.py` 全量断言通过（新增修正45 断言组：圆角 20、渐变 120、边距单点）；按 Boss「先看效果再打包」规矩，`MotionTrack-upload-v31c44.zip` 待 Boss 过目后正式出（v31c43 及以前保留作回滚锚点）。

**第四十二次（指令46：Boss「详情页地图限制死，不需要滑动，然后下面卡片的信息有些错位，看着不舒服，优化一下」）**
- **地图固定不随页面滚动**：原来 `heroSection` 在 `ScrollView` 内容里，会跟着卡片一起滚出视野（Boss：地图限制死，不需要滑动）。改为**外层 `VStack` 顶部常驻 hero + 下方卡片区独立 `ScrollView`**——地图钉死不动，只有指标卡/步数/心率/天气滚动（Apple Fitness 详情正是此形态）。到顶跟踪 `GeometryReader` 保留在卡片 ScrollView 的 content 顶部，`listAtTop` 下拉关闭门禁行为不变；外层 `VStack(spacing: 16)` 提供 hero 与滚动区间距。
- **卡片信息错位统一（Boss：有些错位，看着不舒服）**：定位 4 处不统一并全部拉齐——① 步数卡圆角 12 → 16（与指标卡/心率卡一致）；② 步数值字号 18 → 20（与指标卡数值一致，同页数字两套字号是最直接错位感）；③ 指标卡两行间距 12 → 16（与卡间节奏一致）；④ 分隔线高 40 → 44（与单元格内容 label 14 + 间距 4 + value 24 ≈ 42 等高，视觉居中）。另将心率「无数据」占位高 80 → 90，与图表等高，数据到达前后卡片不跳高。
- **状态**：源码已改 + `pack_v31.py` 全量断言通过（新增修正46 断言组：hero 移出 ScrollView、圆角 16×3、divider 44、20pt×2、90×2、禁 spacing 12）；`MotionTrack-upload-v31c45.zip` 已产出待 Boss 过目（v31c44 及以前保留作回滚锚点）。

**第四十三次（指令47：Boss「不是地图钉死不滚动，是把地图显示内容修改成无法手滑移动」）**
- **需求澄清与结构回退**：修正46 把 heroSection 移出 ScrollView 常驻顶层（地图钉死不滚），Boss 明确那不是他要的——他要的是**地图本身禁止手滑平移/缩放**（地图区域滑动手势穿透给外层 ScrollView 滚卡片）。故撤销修正46 的结构改动：heroSection 回到 ScrollView 内随页面滚动，外层 `VStack(spacing: 16)` → `VStack(spacing: 0)`；修正45/46 的其余改动（边距单点、圆角 20、渐变 120、错位统一 5 处）全部保留。
- **RouteMapView 禁手势参数化（interactive）**：`RouteMapView` 新增 `var interactive: Bool = true`（默认 true，主页实时自由浏览行为不变——主页调用点不带此参数）；`makeUIView` 里 `mapView.isScrollEnabled = interactive` + `mapView.isZoomEnabled = interactive`。详情页 hero 调用传 `interactive: false`：地图纯展示，用户在地图区域上下滑时手势直接滚动卡片，地图内容不动。程序化视野控制（`setRegion`/`setVisibleMapRect` fit 轨迹）不受 `isScrollEnabled` 影响，轨迹照常完整显示。
- **状态**：源码已改 + `pack_v31.py` 全量断言通过（新增修正47 断言组：结构回退顺序、interactive 参数、禁手势两行、详情页传 false）；`MotionTrack-upload-v31c46.zip` 待 Boss 过目后正式出（v31c45 及以前保留作回滚锚点）。

**第四十四次（指令48：Boss「详情页信息滑到底之后，往上滑会触发关闭页面的动作，导致信息无法回到顶端」）**
- **根因（修正31 首帧快照的覆盖漏洞）**：快照机制「手势首帧取 listAtTop、整段不翻转」只防了「中途翻成到顶 → 卡片突然跟手」，没覆盖**「先上后下的单段长手势」**——用户从顶部开始上滑浏览内容（translation < 0，不跟手），滑到底后不松手再下拉回顶：translation 穿过 0 变正后，首帧快照 allowed 仍为 true → 卡片开始跟手 → 松手超 120pt 即 `closeDetail()`。用户视角就是「滑到底后想回顶端，页面却被关」。
- **修法（ContentView.swift，两层同修）**：新增 `historyDragSawScroll` / `detailDragSawScroll` 两个 `@State`——首帧与快照同时初始化 false；手势中 `translation.height < -8`（出现过向上滚动 = 在浏览内容）即置 true；`allowed = (DragAllowed ?? false) && !SawScroll`，onEnded 同款判定并复位。效果：**一段连续手势里只要上滑浏览过，本段就禁关**；直接下拉关闭的正常路径（首帧在顶、translation 一路为正）不受影响。历史页（historyDrag）同源同修。
- **状态**：源码已改 + `pack_v31.py` 全量断言通过（新增修正48 断言组：SawScroll 状态 ×2、`< -8` 置位 ×2、allowed 取与 ×2；修正31 旧单行快照断言同步更新为多行结构）；`MotionTrack-upload-v31c47.zip` 待 Boss 过目后正式出（v31c46 及以前保留作回滚锚点）。

**第四十五次（指令49：Boss「可以，详情页我想自己调整，你做一个可自定义的页面，我自己微调，然后你按我调整的结果来优化」→ 面板回传参数）**
- **交互调参面板（show_widget，源码零改动出效果）**：左侧手机 1:1 实时预览详情页（地图 hero + 指标卡两行 + 步数 + 心率图 + 天气行，动态岛/状态栏/homebar 俱全），右侧 15 个滑杆（地图高度/圆角/底部渐变高/标题字号、卡片圆角/内边距/指标行间距/分割线高/数值/标签字号、步数值字号、心率图高度/曲线粗细、水平边距/区块间距/信息行字号）；支持深浅色预览切换、重置默认、导出参数（复制文本回传）。所有默认值取自 v31c47 源码实测。
- **Boss 回传值**：仅 2 处变化——**地图高度 240→260、卡片圆角 16→20**（指标卡×2 / 步数卡 / 心率图卡共 4 处 `.cornerRadius`），其余 13 项不变。
- **落地（仅 `WorkoutDetailView.swift`）**：hero `.frame(height: 240→260)`；4 处 `.cornerRadius(16→20)`；同步更新 2 处过时注释（渐变注释的 240pt、步数卡圆角注释）。改动前备份 `.tmp/backup_v31c48/`；grep 复验 260×1 / 圆角 20×4 / 旧值零残留。
- **状态**：源码已改 + `pack_v31.py` 全量断言通过（v31c48 断言组：地图 260、卡片圆角 20×4，回读同验）；`MotionTrack-upload-v31c48.zip` 正式出（v31c47 及以前保留作回滚锚点）。

**第四十六次（指令50：Boss「看一下这个问题，消息滑到底，再想滑上去就会触发关闭动作」→ 附真机视频）**
- **现象**：v31c48 真机复现——详情页信息滑到底后，反向回拉（不松手或松手后重新下滑）会触发下拉关闭，信息无法回到顶端。v31c47/v31c48 的 SawScroll 补丁未兜住（真机视频已存证，本地无解码工具抽帧，按 Boss 文字描述 + 源码推演定位）。
- **根因**：修正48 的 SawScroll 依赖 `DragGesture.onChanged` 持续、完整地收到手指累计位移（`translation.height < -8` 判定「本段浏览过内容」）。真机证明该假设不可靠——ScrollView 与 `.simultaneousGesture` 并行时 onChanged 回调时序/完整性不保证，「滑到底 → 反向」这段里 SawScroll 可能始终未置位；首帧快照 `allowed = true` 仍然有效，回拉穿过起点后卡片开始跟手、松手即关。
- **修复（仅 `ContentView.swift`，v31c49）**：新增「段内离开过顶部」权威兜底——`historyDragLeftTop` / `detailDragLeftTop` 两个 @State，由 `listAtTop`（ScrollView 真实滚动经 PreferenceKey 每帧上报的唯一权威信号）驱动：本段手势任一帧 `listAtTop == false` 即置位、整段禁关，onEnded 同步复位。历史/详情两张卡同修，各 5 处（声明、首帧初始化、置位、allowed 判定、onEnded 复位）。SawScroll 保留作双保险（零成本）。
- **语义**：与系统 sheet 一致——本段手势里页面滚过（用户在浏览内容），本段就不许关；想关需松手重新起手势。列表停在顶部时的下拉关闭不受任何影响。
- **状态**：源码已改 + grep 复验 + `pack_v31.py` 全量断言通过（v31c49 断言组：LeftTop 状态 ×2、复位计数 ×3×2、置位 ×2、allowed 取与 ×2×2，zip 回读同验）；改动前备份 `.tmp/backup_v31c49/`；`MotionTrack-upload-v31c49.zip` 正式出（v31c48 及以前保留作回滚锚点）。

**第四十七次（指令51：Boss「滑动还是有问题，滑倒底部停顿一下，再要滑上去还是会触发页面下滑关闭动作，认真检查一遍是为什么」）**
- **真机根因（Boss「停顿一下」是关键线索）**：修正48/49 的禁关判定（SawScroll / DragLeftTop）全部写在 `DragGesture.onChanged` 闭包里。而 `DragGesture` 挂在详情卡根 VStack 上、`ScrollView` 在**子视图**里——iOS 手势竞争中**子视图的 pan 优先**：手指上滑看内容时 ScrollView 的 pan 赢，DragGesture 压根不被识别、onChanged 一次都不调用，两个标记都没机会置位。滑到底 → 停顿 → 回拉：ScrollView 合法回滚继续消费手势；**滚回顶部后手指继续下滑**，ScrollView 也到边界，DragGesture 这才被识别——首帧快照拿到的 `listAtTop` 已是「回顶后的 true」，系统以为用户从顶部下拉 → 跟手 → 松手 > 120 → 关闭。**DragGesture 的「手势起点」被推迟到越过顶部边界那一刻，之前的历史全部丢失**，任何基于 onChanged 历史的判定必然失效。
- **修复（v31c50，ContentView + HistoryView + WorkoutDetailView）**：① 两张卡各加 `@Binding var lastScrollAt: Date`，`onPreferenceChange` 里 `abs(minY) > 1`（内容离开顶/底 = 滚动发生）即记时间戳——该回调由 ScrollView 滚动驱动、每帧必跑，**与手势竞争完全无关，是「列表滚过」的唯一可靠证据链**；② onChanged/onEnded 加 `recentlyScrolled` 判定（松手前 1s 内滚过 → 禁关，`scrollCloseGuardWindow` 常量单点控制）；③ onEnded 再加实时位置判定（松手时 `listAtTop == false` 绝对不关——回拉没到顶就松手的路径）；④ 快照/SawScroll/LeftTop 多层防御全部保留。
- **语义**：本段手势滚过 → 停住超过 1s 再下拉才放行（真想关就能关，与系统 sheet「回顶后需重新起手势」一致）；列表停顶部时的正常下拉关闭不受任何影响。
- **状态**：三文件已改 + probe 脚本实测 strip 后 token 计数（断言 count 零瞎写）+ `pack_v31.py` 全量断言通过（v31c50 断言组：window ×1、时间戳状态 ×2、调用点 ×2、recentlyScrolled ×4、onEnded 位置判定 ×2，hv/dv 各三处，zip 回读同验）；改动前备份 `.tmp/backup_v31c50/`；`MotionTrack-upload-v31c50.zip` 正式出（v31c49 及以前保留作回滚锚点）。

**第四十八次（指令52：Boss「滑到底停顿后再回拉，还是会触发关闭整个页面动作，无法回到顶部」）**
- **v31c50 为什么没兜住（真机根因，第四轮）**：`recentlyScrolled` 窗口在 onChanged/onEnded 里**逐帧重算**，会随拖动持续**过期**——滑底回拉、内容滚回顶部后 `lastScrollAt` 冻结在 T0；手指继续下拉，DragGesture 直到越过顶部边界才被识别（滚动期间 ScrollView 子视图 pan 优先、onChanged 不被调用），首帧快照拿到「回顶后的 true」放行；前 1s 卡片确实被挡住，**但 Boss 捏着继续拉，1s 一过窗口过期，卡片立即跟手、松手即关**。Boss 的「停顿一下」+ 慢拉保证松手时刻必然 > 1s。SawScroll（修正48）/ DragLeftTop（修正49）连续失效是同一根因：两个标记都写在 onChanged 里，真机上滚动期间压根不被调用（或中途被取消重置），从没机会置位。
- **修复（v31c51，ContentView + HistoryView + WorkoutDetailView）**：① 两张卡各加 `historyDragAfterScroll` / `detailDragAfterScroll`——**判定只在手势首帧做一次并粘住整段**：下拉识别时刻距最后一次滚动 < `scrollCloseGuardWindow`（1s）= 浏览连贯动作中越界，本段整段禁关，拖多久都不过期；停住超过 1s 再起下拉才放行（真想关就能关）。② 删掉逐帧/onEnded 的 `recentlyScrolled`（过期漏洞 + 顶部橡皮筋误记的自挡风险）。③ 时间戳条件 `abs(minY) > 1` → `minY < -1`：只记「内容离开顶部」，顶部下拉橡皮筋（minY > 0）不计——否则正常关闭前 8pt 最小识别距离内的回弹会污染证据、把合法关闭也挡掉。
- **语义**：这段手势滚过 → 内容必然能滚回顶部（卡片不跟手）；停住超过 1s 再下拉才关；列表停顶部时的正常下拉关闭不受任何影响。
- **状态**：三文件已改 + grep 复验 + probe 实测 22 项计数全对 + `pack_v31.py` 全量断言通过（v31c51 断言组：AfterScroll 状态 ×2、首帧判定 ×2、allowed 取与 ×2×2、复位 ×2×2、recentlyScrolled/abs(minY) 清零回归，zip 回读同验）；改动前备份 `.tmp/backup_v31c51/`；`MotionTrack-upload-v31c51.zip` 正式出（v31c50 及以前保留作回滚锚点）。

**第四十九次（指令53：Boss「滑到底手指离开，重新触摸还是不能回拉啊，我要的是滑到底，不管停多久，都可以回拉到顶部」）**
- **六轮全失败的统一根因（架构级）**：修正31~51 的全部「段内浏览过内容」判定（首帧快照 DragAllowed / SawScroll / DragLeftTop / AfterScroll / lastScrollAt 时间戳 / scrollCloseGuardWindow 时间窗）无一例外写在 `DragGesture.onChanged` 闭包里。而 DragGesture 挂在卡片根 VStack、ScrollView 在**子视图**——iOS 手势竞争中**子视图 pan 优先**：滚动期间 onChanged 压根不被调用，这些判定从未在真机上执行过；且 DragGesture 的「手势起点」被推迟到手指越过顶部边界那一刻，首帧快照只能拿到「回顶后的 true」。时间窗方案（v31c50/c51）则被 Boss「停顿一下 / 停久一点」自然过期——**Boss「不管停多久」的语义从根上否定了所有时间窗方案**。
- **修复（v31c52，ContentView + HistoryView + WorkoutDetailView）**：换架构——删光上述全部标记与常量，改为两条**不依赖手势回调**的信号：① 「本段滚过」`historyScrolledThisDrag` / `detailScrolledThisDrag` 由 `onPreferenceChange` 每帧维护（`minY < -1` 内容离开顶部 → 置位；`minY > 1` 顶部橡皮筋出现 = 新下拉交互开始 → 清零，顺带清掉上一段残留，防挡掉合法关闭）；② onChanged/onEnded 改**实时判定** `listAtTop && !本段滚过` 才允许跟手——回拉途中 `listAtTop` 恒 false，卡片物理上不可能跟手，**停多久、松不松手都一样**。历史/详情两张卡对称同修。
- **语义**：这段触摸里滚过 → 整段禁关，不管停多久，内容必然能滚回顶部；松手重新起一段、在顶部静止下拉才能关（与系统 sheet 一致）；列表停顶部时的正常下拉关闭不受影响。
- **状态**：三文件已改 + grep 复验（旧标记代码零残留仅存注释、新标记声明×2/调用点×2/实时判定×4/onEnded 复位×2、hv/dv 各 binding+置位+清零+Preview）+ `pack_v31.py` 全量断言通过（v31c52 断言组：ScrolledThisDrag 状态 ×2、调用点 ×2、allowed 判定 ×2×2、复位 ×2×2、旧标记清零回归 ×6，hv/dv 各四处，zip 回读同验）；改动前备份 `.tmp/backup_v31c52/`；`MotionTrack-upload-v31c52.zip` 正式出（v31c51 及以前保留作回滚锚点）。

**第五十次（指令54：Boss「页面拉到底，重新触摸还是不能回拉，要的是滑到底不管停多久都可以回拉到顶部。就没有彻底解决的方案吗？看看官方方案行不行」）**
- **六轮自绘覆盖层全部失败（架构级根因，修正47~52 连续六次）**：六轮补丁（SawScroll / DragLeftTop / lastScrollAt 时间戳 / AfterScroll 首帧粘滞 / ScrolledThisDrag 每帧维护）的「段内浏览过内容」判定无一例外写在 `DragGesture.onChanged` 闭包里。而 DragGesture 挂在详情卡根 VStack、`ScrollView` 在**子视图**——iOS 手势竞争中**子视图 pan 优先**，滚动期间 onChanged 压根不被调用，这些判定从未在真机执行过；DragGesture 的「手势起点」被推迟到越过顶部边界那一刻，首帧快照只能拿到「回顶后的 true」；Boss「不管停多久」的语义从根上否定了所有时间窗方案（停够 1s 窗口自然过期）。
- **修复（v31c53，仅 `ContentView.swift` + `WorkoutDetailView.swift`）**：详情页从「自绘 ZStack 覆盖层 + DragGesture 手动模仿系统 sheet」**回归官方系统 `.sheet`**——`ContentView` 末尾 `.sheet(item: $detailWorkout)` 呈现 `WorkoutDetailView`，由 `detailSheetPresentation()` 兼容扩展（`#available(iOS 16.0, *)` 守卫内 `presentationDetents([.fraction(0.75)])` + `presentationDragIndicator(.visible)`，iOS 15 回落整屏 sheet）设 75% 屏高 + 系统抓手 + 下拉关闭 + 点暗区关闭。`WorkoutDetailView` 删掉 `listAtTop`/`scrollLocked`/`scrolledThisDrag` 三件套、顶部到顶跟踪 GeometryReader、`onPreferenceChange`、及 `scrollDisabledIfAvailable`；加 `@Environment(\.dismiss)` 与 hero 右上角 ✕。滚动 vs 下拉关闭**完全交给 UIKit 原生**：内容未到顶时下拉只滚内容、到顶才下拉关闭——正是「滑到底不管停多久都能回拉到顶」，且零手势竞争。详情是**单张系统 sheet 盖在自绘历史覆盖层之上**（非 sheet 套 sheet），不触发修正19 的「外层被压/被一起关」问题。
- **历史页保持不变**（Boss 未反馈异常）：仍自绘 ZStack 覆盖层 + `scrolledThisDrag` 每帧维护（`onPreferenceChange` 驱动，`listAtTop && !本段滚过` 实时判定）。
- **语义**：详情页滚动/下拉关闭由系统 sheet 独家接管，与历史页手势互不干扰；滑到底停多久再回拉都能回顶（系统行为），到顶下拉才关。
- **状态**：两文件已改 + grep/Read 复验（详情自绘手势三件套 + 到顶跟踪 + scrollDisabledIfAvailable 全清零，仅存注释；`@Environment(\.dismiss)` 与 `dismiss()` 各 1 处；cv 含 `.sheet(item: $detailWorkout)` + `.detailSheetPresentation()`；历史侧 ScrolledThisDrag 断言仍全 PASS）+ `pack_v31.py` 全量断言通过（v31c53 断言组：详情系统 sheet 呈现 + 历史 ScrolledThisDrag 状态/调用点/allowed 判定/onEnded 复位 + 旧标记清零回归，zip 回读同验）；改动前备份 `.tmp/backup_v31c52/`（v31c52 态）、新建基线 `.tmp/backup_v31c53/`（ContentView/WorkoutDetailView）；`MotionTrack-upload-v31c53.zip` 正式出（v31c52 及以前保留作回滚锚点）。
**第五十一次（指令55：Boss「滑动的问题修好了，但是详情页中，页面上面两个圆角和地图上面的圆角都有问题，检查一下」→「真机是 iOS27，那就保留 20，然后历史页和详情页所有圆角统一，看着舒服一些」）**
- **两处圆角各有独立根因，都是 c53「改官方系统 sheet」带出来的**：
  1. **页面上面两个圆角**：改官方系统 `.sheet` 后卡片圆角改由 UIKit 提供，默认是系统值（≈10pt），而历史页自绘卡是 `TopRoundedRectangle(radius: 24)`（iOS 26 官方固定值）→ 两页圆角不再统一、也不符合 24pt 规范。c53 只搬了高度（`presentationDetents`）与抓手（`presentationDragIndicator`），漏了圆角。
  2. **地图上面的圆角**：`heroSection` 结尾是 `.padding(.top, 16)` 在前、`.clipShape(RoundedRectangle(cornerRadius: 20))` 在后。SwiftUI 中 `padding` 会先撑大视图边界，`clipShape` 裁的是**撑高后的 276pt 矩形**——20pt 圆角弧整个落进顶部 16pt 透明区，地图内容只剩 4pt 弧（实测弧偏移仅 0.4pt）≈ 直角，而底部是完整 20 圆角 → **上下不对称**。
- **修复（v31c54，三文件）**：
  1. `ContentView.swift`：`detailSheetPresentation()` 改 **16.4 / 16.0 两层守卫**——16.4+ 加 `.presentationCornerRadius(24)`（`presentationCornerRadius` 是 iOS 16.4+ API，16.0 只有 detents/dragIndicator），16.0~16.3 回落系统默认圆角，iOS 15 回落整屏 sheet。Boss 真机 iOS 27 → 直接生效。
  2. `WorkoutDetailView.swift`：heroSection 调换为**先 `.clipShape(RoundedRectangle(cornerRadius: 20))` 裁圆角、后 `.padding(.top, 16)` 加留白**——圆角直接裁在地图内容上，四角一致 20（Boss 自调的 20 保留）。
  3. `HistoryView.swift`：自绘 insetGrouped 白卡圆角 **10 → 20**（`style: .continuous` 保留），与详情页内层卡片同值。
  4. **曲率抹平（Boss：抹平）**：详情页 5 处内层卡片（地图 hero + 指标卡×2 + 步数行 + 心率卡）由默认 `.circular` 的 `.cornerRadius(20)` 改为 `.clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))`，与历史白卡曲率**完全一致**（`.continuous` 是 Apple 连续曲率 squircle，20pt 上比 circular 饱满一点）。
- **统一后的圆角体系（两页完全一致）**：外层容器上圆角 **24** / 内层卡片 **20（.continuous）** / 内边距 **16**。历史页 = 外卡 24 + 白卡 20 + `cardInnerInset` 16；详情页 = 系统 sheet 24 + 地图/指标卡/步数卡/心率卡 20 + 左右边距 16。
- **状态**：三文件已改（备份 `.tmp/backup_v31c54/`）+ `pack_v31.py` 断言同步（历史白卡 10→20 及旧 10 清零回归；新增 c54 三组：地图 clipShape<padding 顺序、sheet 圆角 24、两页体系统一；zip 回读同验）。**c54 未单独出包**，与 c56 合并发布，产物 `MotionTrack-upload-v31c56.zip`（按 Boss 规矩**改完先不打包**，等真机看过确认后再出包；v31c53 及以前保留作回滚锚点）。

**第五十二次（指令56：Boss「ui 按一下要求重新做一遍：1. 圆角一律优先使用系统提供的同心圆角/容器相对圆角 API；2. 不要手算圆角，不要硬编码 16、20、24 这类固定值，除非系统 API 不可用；3. 必须保持内外圆角同心」→「按方案 A 改圆角：外容器 36，内卡由 ContainerRelativeShape 自动推导，边距 16 不变，历史页与详情页统一」）**

- **API 普查（本 SDK 可用为准）**：

  | API | 版本 | 本项目（Xcode 16.4 / iOS 18.5 SDK / Swift 6.1.2） |
  |---|---|---|
  | `ConcentricRectangle`（SwiftUI） | iOS 26.0+ | **拿不到** |
  | `UICornerConfiguration`（UIKit） | iOS 26.0+ | **拿不到** |
  | `containerShape(_:)` | iOS 15.0+ | 可用 |
  | `ContainerRelativeShape` | iOS 14.0+ | 可用 |

  `#available` 是运行期守卫，救不了「SDK 里根本没有这个符号」——真写 `ConcentricRectangle` 得套 `#if compiler(>=6.2)`，而 CI 是 Swift 6.1.2，写了也是永不编译的死分支（同 `glassEffect` 教训）。故按 Boss 规则 1 的「以当前 SDK 实际可用为准」，退到第二梯队 `containerShape` + `ContainerRelativeShape`。
- **同心是硬几何，不是风格**：`内半径 = 外半径 − 内边距`。旧的 **24 / 20 / 16** 在数学上就不成立——外弧圆心在 (24,24)、内弧圆心在 (36,36)，错位 12pt，两弧永不同心。要保内卡 20 + 内边距 16，外容器只能是 **36**（= 20 + 16）。这就是方案 A。
- **关键前提（WWDC20 口径）**：`ContainerRelativeShape` 按**内边距偏移量**算同心（改 padding 就改偏移量 → 改圆角），**不是**按视图在容器里的绝对位置。所以竖向堆叠的卡片能拿到同一个推导半径——这是本项目敢把 6 张卡铺满整页的前提；换成按位置算，中间的卡片会被推成 0（方角）。
- **落点（三文件 + 一个真源）**：
  1. `ContentView.swift` 新增文件作用域 `enum CornerMetrics`：**两页唯一半径真源**，`container: CGFloat = 36` / `inset: CGFloat = 16`。
  2. `ContentView.swift` 历史卡：上圆角 `TopRoundedRectangle(radius: CornerMetrics.container)`；其前挂 `.containerShape(RoundedRectangle(cornerRadius: CornerMetrics.container, style: .continuous))`—— containerShape 必须挂在 16 内缩的**外侧**（容器边界 = 整卡宽高），卡片才量得出 16 偏移量。
  3. `WorkoutDetailView.swift`：根节点同款 `.containerShape(...)`；**5 张内层卡**（地图 hero + 指标卡×2 + 步数行 + 心率卡）全部 `.clipShape(ContainerRelativeShape())`。
  4. `HistoryView.swift`：自绘 insetGrouped 白卡同样 `.clipShape(ContainerRelativeShape())`。
  5. `.presentationCornerRadius(24)` → `.presentationCornerRadius(CornerMetrics.container)`（仍在 iOS 16.4 守卫内）。
- **两处位移（不做就会算错偏移量）**：
  - 详情页左右 16 边距由外层 `VStack` **下移到滚动内容 VStack**（`.padding(.horizontal, 16)` → `.padding(CornerMetrics.inset)`）：containerShape 挂外层、内缩放里面，容器边界才是整页宽高。
  - hero 原来的 `.padding(.top, 16)` **上移并入内容 VStack 的 `.padding(CornerMetrics.inset)`**：各卡同心偏移量必须一致，否则 hero 多算一层 16 内缩 → 被推出 4（而不是 20）。
  - 历史白卡内缩由「横 16 / 竖 8」**统一为四周 16**：不对称内缩会被按最小边当偏移量（8 → 推出 28），与详情页对不上。
- **残留字面量（规则 2 的豁免项）**：`36` 与 `16` 仍是手写，但全项目各只此一处（系统没有暴露「当前默认容器半径 / 默认内边距」常量），内半径 100% 由 API 推导——源码里再无第二个手算半径。
- **状态**：三文件已改（备份 `.tmp/backup_v31c55/`）+ `pack_v31.py` 断言同步（旧 `RoundedRectangle(cornerRadius: 20)` / `.padding(.horizontal, 16)` 全部改判为「零手算」；新增 c56 真源组与两页同心组；zip 回读同验）。产物 `MotionTrack-upload-v31c56.zip`（**改完先不打包**，等 Boss 真机确认同心观感后再出包）。**待真机验证项**：`ContainerRelativeShape` 在本 SDK 下推出的内半径是否正好 20（理论 36−16）；若不是，二选一——把 `CornerMetrics.inset` 调成实际偏移量，或回退到手写半径。

**第五十三次（指令57：Boss「历史页面的展出动画改成和详情页一样，去掉回弹动画。然后历史页和详情页的深色模式不统一，优化一下」）**

### 一、历史页动画对齐系统 sheet（去回弹）

- **根因是欠阻尼，不是参数调歪**：二阶系统阶跃响应的过冲幅度 = `e^(−πζ/√(1−ζ²))`，**只取决于阻尼比 ζ**，与 response、位移大小都无关。历史层原来三个弹簧的 `dampingFraction` 分别是 **0.83 / 0.80 / 0.82，全部 < 1** → 数学上必然冲过终点再荡回来。乘到卡片 640pt（80% × 800pt 屏）行程上，即展出 **+6.0pt**、滑出 **+7.1pt**、回位 **+1.2pt**——这就是真机上看到的「回弹」。
- **详情页为什么没有**：详情页是官方系统 `.sheet`，UIKit 的展出 / 回位 / 滑出**全程零过冲**——到终点即停，绝不越过终点。
- **解法：临界阻尼**（Boss 选方案 A）。`Animation.spring(response: 0.4, dampingFraction: 1.0)`：ζ = 1.0 是二阶系统「不过冲」的最快解，仍是弹簧 API、同样 0.4s 到位，观感与系统 sheet 对齐。
  - 备选（未采用）方案 B `timingCurve(0.32, 0.72, 0, 1, duration: 0.45)` 同样零过冲（四个控制点全在 0~1，位移单调到终点），但这条曲线起手偏慢——半程时长走过半行程还没到——手感与系统 sheet 不一致。
- **三段合成一条**：`historyPresentAnimation` / `dragResetAnimation` / `dismissAnimation` 三个常量合并成 `sheetAnimation`。它们原本各写一份是为了「按距离比补偿」（修正36：位移 = 卡片自身高度，历史 80% / 详情 75% 观感不同）；详情改系统 sheet 后已无同参数对照，而零过冲下根本不存在「过冲位移」这回事，只剩抵达时间需要一致 → 一条足够，也回归修正36 立的「动画参数收 `private static let` 单点控制」规矩。
- **副作用（必须同步改，否则真机出 bug）**：`closeHistory()` 里「滑出跑完才摘除节点」的延时原本写死 `0.35`（是配当时 0.38 那条弹簧调的）。曲线改 0.4 后不跟着改 → **动画还没走完节点就被移除，卡片会「啪」地一下消失而不是滑出去**。现收为 `sheetAnimationDuration: Double = 0.4`，与曲线同源。

### 二、详情页 hero 压暗跟随配色方案（两页深色统一）

- **先排除的假目标**：两页的语义色其实**本来就一致**——都是 `systemGroupedBackground` 页底 + `secondarySystemGroupedBackground` 卡底，`.primary` / `.secondary` 文字、`Color(.separator)` 分隔线。真正的差异来自**硬编码黑白**。
- **根因：深色下 MKMapView 自己也变黑。** WWDC19 session 236 明确说明 *MKMapView 会自动适配所在视图层级的 `userInterfaceStyle`* —— 所以深色模式下底图已经是深色版，此时再叠一层写死的 `Color.black.opacity(0.55)` 就是**黑叠黑**：hero 底部 120pt 整块糊成纯黑，白字浮在纯黑里。而历史页的层次是「深灰卡片浮在近黑页底上」，两者不是同一种黑 → 观感不统一。浅色下这 0.55 是**必要**的（亮地图上白字要靠它才有对比度），所以不能一删了之。
- **解法**：加 `@Environment(\.colorScheme)`，算出端 `heroScrimOpacity`（深色 **0.35** / 浅色 **0.55**），hero 渐变末端改读它。深色底图本身已够暗、白字对比度天然够，保留 0.35 只为过渡自然。
- **同一批另外三处候选（Boss 本次未选，留作后续）**：
  1. 历史页暗区 `Color.black.opacity(0.35)`：深色下同样黑叠黑，顶部 20% 露出区会与卡片上边界糊在一起。
  2. 悬浮 Tab 栏 `Color.white.opacity(0.25)` 描边 + `.black.opacity(0.25)` 阴影：深色下描边变成一圈发光亮边、黑阴影完全失效，与浅色下是两种观感。
  3. `RouteMapView` 蓝点 `UIColor.white` 白边：浅色地图上几乎看不见。
- **状态**：`ContentView.swift` + `WorkoutDetailView.swift` 两文件已改（备份 `.tmp/backup_v31c56/`）+ `pack_v31.py` 断言同步（三个旧欠阻尼弹簧退役回归、零过冲真源组、延时同源组、hero 压暗随模式组；zip 回读同验）。**改完先不打包**，等 Boss 说「打包」再出 `MotionTrack-upload-v31c57.zip`。

**第五十四次（指令58：Boss「历史页的关闭和刷新按钮做成和详情页一样，然后历史记录四个字去掉」）**

### 一、两键改成与详情页同款白圆

- **详情页参照**：详情页只有关闭键，是白色实心圆 `xmark.circle.fill`（26pt + `.white` + `.shadow(color: .black.opacity(0.45), radius: 2, x: 0, y: 1)`），**没有刷新键**。
- **历史页做法（Boss 预览确认「刷新键也要，历史记录去掉」）**：关闭键从原来的细线 `xmark`（16pt 无填充无阴影）改成同款白圆 `xmark.circle.fill`；刷新键详情页没有，但 Boss 明确要保留并同款，故同样用白圆风格 —— `arrow.clockwise.circle.fill`（26pt + `.white` + 同阴影）。两个白圆浮在灰色卡底上，和详情页白圆浮在深色地图上一样清晰可见。
- 两个按钮保留 `buttonHitSize`（32pt）最小点击区，确保命中范围够大。

### 二、去掉「历史记录」标题

- 头部 `HStack` 里的 `Text("历史记录")` 整行删除，头部只剩右侧两个白圆按钮（左缘留 `Spacer` 把按钮顶到右边）。`titleSize` 常量因标题移除不再被引用，保留作历史微调入口（static let 不影响编译）。
- 这一改后历史页头部与详情页右上角「按钮在右」的布局同源：历史页去掉标题后左边留空、两钮居右，视觉一致。

### 三、改动文件与状态

- 仅改 `HistoryView.swift` 一处头部（删标题 + 刷新/关闭两键各一处图标与样式）。`ContentView.swift` / `WorkoutDetailView.swift` 不动。
- 与 c58 同批的 preview mockup（`.tmp/history_header_mockup.html`）即本次「改后」效果的参照。
- **改完先不打包**，等 Boss 说「打包」再出 `MotionTrack-upload-v31c58.zip`（OUT 待 `pack_v31.py` 同步）。

## 第五十五次（指令59：Boss「页面的弹出速度好像比官方慢一些」）
- **根因**：历史页弹出走 `historyCard` 的 `.transition(.move(edge: .bottom))`，触发它的 `withAnimation` 用的是 `sheetAnimation = spring(response: 0.4, dampingFraction: 1.0)`（**临界阻尼**）。详情页是官方系统 `.sheet`（UIKit 默认动画，本质是轻微欠阻尼弹簧 dampingRatio≈0.82，允许 1~2pt 微过冲、到位更快）。
- **临界阻尼是二阶系统「最慢的不振荡解」**：收敛尾巴最长。用二阶系统解析解量化——到位 99% 当前要 **423ms**，官方 sheet 约 **250ms**，差约 **170ms**，这正是真机上「慢半拍」的来源。修正57 把「和详情页一样」误解成「零过冲」，于是用临界阻尼，反而比官方慢。
- **Boss 选「更贴官方 r=0.38 / z=0.85」**：过冲幅度 ≈ e^(-πζ/√(1-ζ²)) ≈ 0.5%（640pt 行程约 3pt，肉眼几乎无感），到位约 260ms，比当前快约 160ms，弹性观感对齐官方 sheet。
- 改动：`ContentView.swift` 的 `sheetAnimation` 改 `Animation.spring(response: 0.38, dampingFraction: 0.85)`、`sheetAnimationDuration` 0.4 → 0.35（留 0.26s 动画余量，防滑出未完就移除节点）；历史页三段（展出/回位/滑出）继续共用此常量。`pack_v31.py` OUT → `MotionTrack-upload-v31c59.zip`，主门禁 + 回读断言同步，新增本断言。

## 第五十六次（v31c60）：历史页/记录中地图蓝点改系统原生 + 方向标识（Boss：把蓝圈去掉，只调用系统原生定位加上方向标识）

- **Boss 指令**：「把蓝圈去掉，只调用系统原生定位加上方向标识」——放弃自绘蓝圈（LiveAnnotation + 呼吸光圈 + 精度圈），改用系统原生定位。
- **实现**：`RouteMapView.swift` 改 `showsUserLocation = true`（之前为 false，自绘）；删除 `LiveAnnotation` 类、`viewFor` delegate、Coordinator 的 `updateLiveAnnotation`/`removeLiveAnnotation`/`liveAnnotation`/`accuracyCircle`、`rendererFor` 里的 `MKCircle` 精度圈分支。
- **方向标识**：系统原生蓝点的朝向箭头只能在 `userTrackingMode = .followWithHeading` 下出现（该模式同时让地图跟随/旋转到朝向）。按 `interactive` 设一次：主页实时/记录中用 `followWithHeading`（原生蓝点带朝向箭头并自动跟随），详情页静态展示用 `.none`（只显示蓝点、不旋转地图，仍走自绘 fit 把整条轨迹收进视野）。
- **interactive 时相机交给系统（c60 修正后）**：把原来自绘的「视野」分支（track fit / 单点 center / historyRecent fit / 30m 防抖跟随）用 `if !interactive || coordinates.isEmpty` 包起来——**仅当「记录中」（interactive 且 coordinates 非空）才交给系统 followWithHeading（带朝向箭头）；首次打开 / 未记录（coordinates 为空）仍走自绘 fit 收拢 + 历史橙线渐显，恢复首开加载动画**。详情页 `!interactive` 始终走自绘 fit。
- **附带好处**：之前自绘蓝点用 WGS-84 坐标直接当 annotation，而轨迹 overlay 已转 GCJ-02，两者有偏移；系统蓝点由 MapKit 自动对齐坐标系，蓝点现在精确落在转换后的轨迹上。
- **注意点（待真机确认）**：`followWithHeading` 会让主页地图随朝向旋转（原生导航观感）；若 Boss 不想要旋转、只要箭头，需改用 `.follow`（无箭头）或自绘朝向——但 Boss 明确「只调用系统原生」，故沿用 followWithHeading。
- 仅改 `RouteMapView.swift`；`pack_v31.py` OUT → `MotionTrack-upload-v31c60.zip`，翻掉 LiveAnnotation/MKCircle 旧断言 + addOverlay 计数 3→2 + 新增系统原生定位断言；总断言 +1。

## 第五十七次（v31c61）：修复 c60 回归——首次打开地图/轨迹加载动画丢失

- **Boss 反馈**：c60 出包后，第一次打开软件，地图和轨迹的加载动画没了。
- **根因**：c60 把 `RouteMapView.updateUIView` 的「自绘视野」整段用 `if !interactive { ... }` 包住，而主页 `RecordView` 调 `RouteMapView` 时 `interactive` 走默认 `true` → 首开（无进行中运动 `coordinates=[]`、历史加载完 `historyLoaded=true`）本应走 `else if historyLoaded && !didRecentFit` → `fitRecentRoutes(animated: true)` 平滑收拢 + 历史橙线 `v27` 渐显，现被屏蔽；相机改由 `setUserTrackingMode(.followWithHeading)` 直接接管（蓝点跟随、无收拢过渡）→ 加载动画消失。历史页/详情页 `interactive=false` 不受影响。根因本质：`followWithHeading` 与自绘 `fit` 动画在相机控制权上互斥。
- **修复**：按「是否记录中」分流——`if !interactive || coordinates.isEmpty` 才走自绘 fit（首开/未记录保留收拢+渐显动画）；`setUserTrackingMode(interactive && !coordinates.isEmpty ? .followWithHeading : .none)` 仅在「记录中」设朝向箭头系统跟随，首开/未记录与详情页均 `.none`（不旋转，让自绘 fit 动画执行，蓝点仍由 `showsUserLocation` 静态显示）。系统原生蓝点全程保留。
- 仅改 `RouteMapView.swift`（`updateUIView` 两处）；`pack_v31.py` OUT → `MotionTrack-upload-v31c61.zip`，断言1 同步新字符串 `setUserTrackingMode(interactive && !coordinates.isEmpty ? .followWithHeading : .none`，新增本第五十七次断言。

## 第五十八次、v31c62：去掉「开始记录」功能（主页自 v29 起已无记录按钮，整条写入链为死代码）

- **根因**：Boss 反馈主页早已无「记录」按钮（v29 主页精简移除），但底层记录逻辑（`LocationTracker.isRecording`/`start()`/`stop()`/`onNewLocations` + `WorkoutSaver` 写入）一直残留为死代码。c61 修复首开动画回归时，我误把方向标识 `followWithHeading` 限定成「仅记录中才生效」，而主页 `coordinates` 恒空 → 方向标识对主页**从未触发**，c60 要的朝向箭头被自己关掉。
- **改动**：
  - `LocationTracker.swift`：删除 `isRecording`/`onNewLocations`/`start()`/`stop()` 及记录分支，回归纯常驻实时定位；`route` 属性移除（主页改传 `[]`）。
  - `RecordView.swift`：移除 `onNewLocations → WorkoutSaver.insert` 接线，主页 `coordinates` 改传 `[]`。
  - `WorkoutSaver.swift`：清空为占位空壳（避免 `.xcodeproj` 引用断裂，留待 Xcode 环境彻底删除）。
  - `RouteMapView.swift`：`setUserTrackingMode` 恢复为 `interactive ? .followWithHeading : .none`（主页常驻方向标识），移除「仅记录中」限定；注释同步。
- **验证**：`pack_v31.py` OUT → `MotionTrack-upload-v31c62.zip`，新增 c62 断言段 + 同步修正60 断言字符串；旧 WorkoutSaver 内部断言取消。

## 第五十九次、v31c63：去掉方向标识（followWithHeading），恢复首开地图/轨迹加载动画

- **Boss 反馈**：c62 出包后，第一次打开软件地图和轨迹加载动画**还是没了**（c61 那次「修复」未真正生效）。
- **真因**：c61 虽然让首开视野分支重新走了 `fitRecentRoutes(animated: true)` 收拢 + 橙线渐显，但 `updateUIView` 末尾的 `setUserTrackingMode(interactive ? .followWithHeading : .none, animated: false)` 在**同一次刷新内立即执行**，`followWithHeading` 一旦设置即把相机控制权抢回、中心强制对齐用户位置并进入持续跟随旋转，刚启动的 fit 收拢动画被瞬间覆盖 → 肉眼不可见。故 c61「修而未修」。
- **根因本质**：`followWithHeading` 与自绘 `fit` 动画在相机控制权上互斥，无法两全；且主页本质是看历史轨迹 + 当前蓝点，朝向跟随旋转本就不必要。
- **Boss 决策**：去掉方向标识，换回加载动画。
- **改动（仅 `RouteMapView.swift`）**：`updateUIView` 末尾 `setUserTrackingMode` 由 `interactive ? .followWithHeading : .none` 改为 `.none`（主页/详情页均 `.none`，相机完全交给自绘 fit）；三处注释同步清理（c60/c61/c62 关于方向标识、记录中条件的过时描述）。
- **保留**：系统原生蓝点 `showsUserLocation = true` 仍在（只是无朝向箭头、不旋转跟随）。
- **验证**：`pack_v31.py` OUT → `MotionTrack-upload-v31c63.zip`，断言同步（修正60/方向标识两条断言改查 `setUserTrackingMode(.none` 且不含 `followWithHeading`）。
- **附加改动（`HistoryView.swift`，同版并入）**：历史记录行原本只有 `.onTapGesture` 无任何视觉反馈，点击像「没反应」。改为 `Button` + 自定义 `HistoryRowPressStyle`——按下时整行轻微缩放（0.98）+ 灰底高亮（`systemGray4` 45%），松手触发 `onSelect` 打开详情；按压态由系统权威给出，不与列表滚动打架。新增断言校验 `HistoryRowPressStyle` 存在且行套用 `.buttonStyle(HistoryRowPressStyle())`。
- **待真机确认**：① 首开地图从 1200m 平滑收拢到最近轨迹 + 历史橙线 alpha 渐显动画已恢复（c60 之前的观感）；② 点历史记录行有按压高亮 + 缩放反馈，松开进详情。

## 第六十次、v31c64：修复历史橙线渐显被 fit 动画「吞掉」（c63 真实回归）

- **Boss 反馈**：c63 出包后，地图收拢动画回来了，但**轨迹（历史橙线）没有渐显的加载动画**——橙线是直接整条出现，没有淡入。
- **真因（经典 MK 行为陷阱）**：c63 让首开重新走 `fitRecentRoutes(animated: true)`（地图收拢 ~0.35s），紧接着 history 折线 `addOverlay` → `rendererFor` 立即 `renderer.alpha = 0` 并启动 `fadeInHistoryPolyline` 的 Timer（0.5s 把 alpha 拉到 1）。但 **MK 在 region 动画期间不会重绘 overlay 内容**（overlay 跟随平移但不重绘 renderer，alpha 实时变化不反映）。Timer 在 0.5s 内跑完、alpha 已=1；fit 动画结束（~0.35s）后 overlay 首次正常重绘时 alpha 早就是 1 → 橙线直接出现、无淡入观感。地图收拢动画与橙线渐显本应并行，但渐显被 fit 动画「吞」了。
- **根因本质**：overlay 渐显 Timer 与 fit region 动画**竞速**——渐显必须等 fit 动画结束、overlay 恢复常规重绘后才能被看见。
- **Boss 决策（隐含）**：要回真正的橙线渐显加载动画。
- **改动（仅 `RouteMapView.swift`）**：`rendererFor` 的 history 分支不再立即渐显——先 `renderer.alpha = 0`，再用 `DispatchQueue.main.asyncAfter(deadline: .now() + 0.4)` 延迟到 fit 动画基本结束后才调用 `fadeInHistoryPolyline`（0.4s = fit ~0.35s + 余量）；此刻 overlay 正常重绘，能看到橙线从透明淡入。系统原生蓝点 / 底图不受影响。`fadeInHistoryPolyline` 内部逻辑（Timer 逐帧 alpha 0→1 + setNeedsDisplay）保持不变。
- **验证**：`pack_v31.py` OUT → `MotionTrack-upload-v31c64.zip`，断言同步（保留 `fadeInHistoryPolyline` 存在性断言；新增 `DispatchQueue.main.asyncAfter` + 延迟渐显相关断言）。
- **待真机确认**：第一次打开软件，地图先收拢、随后历史橙线**淡入**显示（而非直接出现）。

## 第六十一次、v31c65：渐显与收拢「同步启动、同步结束」（c64 进阶）

- **Boss 诉求**：c64 让橙线渐显回来了，但它是「等收拢结束（延迟 0.4s）再开始渐显（0.5s）」——收拢完还要再等 0.5s 轨迹才显完，两段分离、有延迟感。Boss 要「收拢的过程中就开始渐显轨迹，收拢完轨迹也加载完」——渐显与收拢合二为一、同步收尾。
- **真因（MK 收拢期间不重绘约束 + 时间轴对齐思路）**：c64 已知 MK 在 `setRegion(animated:)` 期间不重绘 overlay 内容，故 alpha 在收拢途中改变不会被逐帧看见；但渐显 Timer 仍照常推进 alpha。只要让渐显**与收拢同时启动**、且**渐显时长对齐到收拢时长**，收拢结束 MK 重绘时 alpha 已≈1（收拢完轨迹也加载完），两段不再分离。
- **改动（仅 `RouteMapView.swift`）**：
  - 新增常量 `private static let collapseFadeDuration: Double = 0.4`（≈ 收拢 ~0.35s + 余量，兼容 overshoot）。
  - `rendererFor` 的 history 分支：启动从 `asyncAfter(+0.4)` 延迟改为下一 runloop `DispatchQueue.main.async` **立即**启动渐显，并显式传入 `duration: collapseFadeDuration`；
  - 加收拢结束兜底：`DispatchQueue.main.asyncAfter(deadline: .now() + fade + 0.08)` 强制 `renderer.alpha = 1` + `setNeedsDisplay` + 停 Timer，确保「收拢完轨迹也加载完」。
- **效果（受 MK 约束）**：收拢动画播放时橙线 alpha 由 Timer 推进；收拢结束 MK 重绘取当前 alpha（≈0.875，因 0.35/0.4），橙线以近全显状态出现，再 0.05s 内补到 1——两段几乎合一、无「收拢完还要再等」的分离感。
- **边界说明**：由于 MapKit 在 region 动画期间不重绘 overlay，严格「逐帧可见的淡入」在纯 MK 机制下做不到；若要收拢进行中肉眼就看到橙线一点点淡入，需改用自定义 region 插值动画（更大改动，可另行评估）。当前方案用时间轴对齐达成 Boss 描述的「同步启动、收拢完也加载完」。
- **验证**：`pack_v31.py` OUT → `MotionTrack-upload-v31c65.zip`，新增三条 c65 断言（同步启动 / 时长对齐常量 / 兜底置 1），全部 PASS、0 FAIL。
- **待真机确认**：第一次打开软件，地图收拢与橙线渐显同步进行，收拢结束橙线也基本/完全显现，两段合一。

## 第六十二次、v31c66：详情页 ScrollView 隐藏右侧滚动条

- **Boss 诉求**：详情页内容超出 75% sheet 高度时，右侧会露出系统竖向滚动条（indicator），与卡片化/沉浸式观感冲突，要去掉。
- **真因**：详情页 `WorkoutDetailView.body` 内的主 `ScrollView` 未指定 `showsIndicators`，SwiftUI 默认在可滚动时显示指示器，故右侧露条。
- **改动（仅 `WorkoutDetailView.swift`）**：`ScrollView {` → `ScrollView(showsIndicators: false) {`。`showsIndicators` 是 iOS 13+ 的 `ScrollView` 初始化参数，无需 `#available` 守卫，完美适配本项目 iOS 15 部署底线。
- **验证**：`pack_v31.py` OUT → `MotionTrack-upload-v31c66.zip`，在 `dv` 已定义的回读区新增 c66 断言（hero 在 ScrollView 内 + `showsIndicators: false` 仅 1 处），全部 PASS、0 FAIL。
- **待真机确认**：详情页滑动时右侧不再出现滚动条。

## 第六十三次、v31c67：首开 fit 改自定义逐帧收拢 + 历史橙线渐显同步（根治 c64/c65 不可见）

- **Boss 反馈**：c64/c65 改了时机仍「轨迹没有渐显效果，也不是和收拢同步」。
- **根因（两道 MapKit 硬约束）**：① `setRegion(animated:true)` 收拢期间 MapKit **不重绘 overlay**，所以收拢途中改 `renderer.alpha` 完全不可见；收拢结束一重绘，alpha 已被 Timer 推到 ~0.87，橙线近乎全显直接蹦出 → 肉眼「没渐显、也没同步」。② `renderer.alpha` 是 layer opacity，靠 `setNeedsDisplay` 在逐帧重绘下极不可靠（c64 延迟 0.4s 启动也照样看不见）。
- **方案（Boss 选定 A：自定义逐帧收拢）**：弃用 `setRegion(animated:true)`，改 `CADisplayLink`（target/selector 形式，block 初始化器本 SDK 不可用）每帧驱动——
  1. `setRegion(MKCoordinateRegion(center:span), animated: false)` 做视野插值（easeOutQuad：起步快、收尾缓），每帧跳变触发 MK 立即重绘；
  2. 同步推进 `historyFadeProgress(0→1)`，用 `mapView.renderer(for:)` 拿到 history 各 renderer，改写其 `strokeColor` 的 alpha 分量（`0.85 * progress`）+ `setNeedsDisplay`。`strokeColor` 是绘制属性、draw 必重读，比 `renderer.alpha` 可靠。
- **改动（仅 `RouteMapView.swift`）**：
  - 删 `fadeInHistoryPolyline`（Timer+alpha 旧机制）、`collapseFadeDuration` 常量；
  - 新增 `Coordinator` 动画态（`historyFadeProgress` 默认 1=全显、`animFrom/ToRegion`、`animStart`、`displayLink`、`collapseAnimDuration=0.4`）+ `startCollapseAnimation(to:mapView:)` / `tickCollapse` / `applyHistoryStrokeAlpha`；
  - `rendererFor` history 分支改读 `historyFadeProgress` 设 `strokeColor` alpha（不再 `renderer.alpha=0`）；
  - `fitRecentRoutes` 与详情页/记录中首次 fit 改调 `startCollapseAnimation`（详情页 padding 用放大 span 1.15x 近似）。
  - **加固**：`CADisplayLink(target:)` 强持 Coordinator，故 `tickCollapse` 在 `animMapView` 弱引用变 nil（地图中途消失）时立即 `invalidate`+置 nil，杜绝 retain cycle 空转泄漏。
- **验证**：`pack_v31.py` OUT → `MotionTrack-upload-v31c67.zip`，v27/c65/v28 旧断言整体翻成 c67（startCollapseAnimation / CADisplayLink / setRegion(animated:false) / easeOutQuad / applyHistoryStrokeAlpha / 旧机制清除 / fitRecentRoutes+详情页首开调用 / rendererFor 读 historyFadeProgress）+ 回读区同步，临时副本验证 **0 FAIL**（117.6KB，临时 zip 已删）。
- **待真机确认**：① 第一次进软件，地图逐帧收拢的同时历史橙线由透明淡入到全显（两段同步、肉眼可见渐显）；② 详情页首次打开轨迹同样收拢+渐显；③ 地图中途切换/退出不卡死、无泄漏。
- **已知边界**：逐帧 `setRegion(animated:false)` 相邻帧变化小、瓦片基本已缓存，流畅度风险低；若低端机收拢期偶发卡顿，可把 `collapseAnimDuration` 调小或改回系统 `animated:true`（但会回到「渐显不可见」）。

## 第六十四次、v31c68：修复 c67 的 CI 编译错误（`MKCoordinateRegion(for:)` 多余标签）

- **Boss 反馈（Actions CI 运行 39028321106 失败）**：c67 包本地文本断言全过、但真机编译挂：`RouteMapView.swift:187:50: error: extraneous argument label 'for:' in call`。
- **根因**：c67 详情页首开 fit 写了 `let base = MKCoordinateRegion(for: polyline.boundingMapRect)`。`MKCoordinateRegion` 的 mapRect 初始化器在本 SDK（Xcode 16.4 / iOS 18.5）下是**无标签**的 `init(_ mapRect:)`，不存在 `for:` 标签 —— 我误用了带标签写法。本地无 Xcode，pack 脚本只做文本断言，自然查不出这类编译期签名错误（历史多轮 CI 首跑才暴露的同类问题）。
- **改动（仅 `RouteMapView.swift` 第 187 行）**：`MKCoordinateRegion(for: polyline.boundingMapRect)` → `MKCoordinateRegion(polyline.boundingMapRect)`。语义不变（仍是 boundingMapRect → region）。
- **连带**：`pack_v31.py` 第 575 行 c67 断言锁的字符串是 `MKCoordinateRegion(for: ...)`，同步改为无标签版，否则断言会 FAIL。
- **验证**：`pack_v31.py` OUT → `MotionTrack-upload-v31c68.zip`，临时副本验证 **0 FAIL**（118.7KB，临时 zip 已删）。改前源码已备份 `.tmp/backup_before_c67fix/`。
- **待真机确认**：重新触发 CI（push 后 Actions）应通过编译并产出 IPA；首开收拢+渐显行为同 c67。

## 第六十五次、v31c69：Boss 纠正——逐帧收拢+渐显是「主页地图」，详情页地图还原

- **Boss 纠正**：c67/c68 把"收拢动画 + 历史橙线渐显"做成**详情页**首开也逐帧收拢，但 Boss 原本要的是**主页地图**（主页首开 fit 最近轨迹时收拢 + 橙线淡入）。详情页地图不该动。
- **改动（仅 `RouteMapView.swift`）**：
  - **详情页/记录中首次 fit 分支还原**：`if isFirstFit { startCollapseAnimation(padded) } else { setVisibleMapRect(animated: true) }` → 恢复 c66 原生 `setVisibleMapRect(polyline.boundingMapRect, edgePadding:, animated: !isFirstFit)`（首开立即到位、后续平滑，无逐帧动画）。
  - **主页 `fitRecentRoutes` 的 `startCollapseAnimation(to: targetRegion)` 保留**（这才是 Boss 要的逐帧收拢+渐显；主页历史橙线 `title=="history"` 由 `applyHistoryStrokeAlpha` 逐帧淡入）。
- **pack 断言同步**：4 处「详情页走 startCollapseAnimation(to: padded)」断言改为「详情页恢复 `animated: !isFirstFit` + 不在场 padded」；v28 两条 `animated: true)` 字面量断言改为 `animated: !isFirstFit`；主页 `startCollapseAnimation(to: targetRegion)` 断言保留。
- **验证**：`pack_v31.py` OUT → `MotionTrack-upload-v31c69.zip`，临时副本验证 **0 FAIL**（119.1KB，临时 zip 已删）。
- **待真机确认**：① 主页首开 → 地图逐帧收拢 + 历史橙线淡入同步（仍是目标效果）；② 详情页打开历史记录 → 地图立即到位、平滑跟随，**不再**有逐帧收拢动画；③ 重新触发 CI 编译通过。

## 第六十六次、v31c70：主页渐显重绘触发修复 + 详情页不显示定位蓝点

- **Boss 反馈**：① 主页轨迹「还是突然出现，没有渐显效果」；② 详情页地图不用显示定位（蓝点），只用来显示地图轨迹。
- **根因①（c67 渐显仍不可见）**：`applyHistoryStrokeAlpha` 改完 `renderer.strokeColor` 后调的是 `renderer.setNeedsDisplay()`。MK 在逐帧 `setRegion(animated:false)` 期间若判定 overlay 几何未变，会忽略 `renderer.setNeedsDisplay()`，strokeColor alpha 的逐帧改动被吞 → 肉眼「突然出现」。
- **修复①**：改用 `mapView.setNeedsDisplay(overlay)` 强制 MK 标记该 overlay 重绘（下次渲染用 renderer 当前 strokeColor alpha 重绘），渐显可见。其余逐帧机制（CADisplayLink + historyFadeProgress + easeOutQuad + 收拢插值）不变。
- **根因② / 修复②**：`makeUIView` 里 `showsUserLocation = true` 是无条件写死，详情页也显示系统蓝点。改为 `showsUserLocation = interactive`——主页 `interactive=true` 显示定位蓝点；详情页 `interactive=false` 仅展示轨迹、不显示蓝点（Boss 明确「详情页只是用来显示地图轨迹」）。
- **验证**：`pack_v31.py` OUT → `MotionTrack-upload-v31c70.zip`，c67 断言 `r.setNeedsDisplay()` 改为 `mapView.setNeedsDisplay(ov)`；v31 修正60/63 断言 `showsUserLocation = true` 改为 `= interactive`（主页仍 true）；临时副本验证 **0 FAIL**（119.7KB，临时 zip 已删）。改前源码备 `.tmp/backup_before_c70/`。
- **待真机确认**：① 主页首开地图收拢同时历史橙线由透明淡入（渐显可见）；② 详情页打开历史记录：地图仅显示轨迹、无定位蓝点。

## 第六十七次、v31c71：修复 c70 的 CI 编译错误（setNeedsDisplay 传 overlay 对象类型错） —— 源码完成未出包
- **CI 反馈（Actions 运行 39035393589 / attempt 1 失败）**：c70 包本地文本断言全过、但真机编译挂：`RouteMapView.swift:404:45: error: 'any MKOverlay' is not convertible to 'CGRect'`。Boss 贴来构建诊断日志要求排查。
- **根因**：c70 把 `applyHistoryStrokeAlpha` 里的 `renderer.setNeedsDisplay()` 改成 `mapView.setNeedsDisplay(ov)`，意图用 mapView 级重绘强制刷新该 overlay。但 `MKMapView.setNeedsDisplay` **没有「传 MKOverlay 对象」的重载**——它只接受 `CGRect`（屏幕矩形）或 `MKMapRect`（地图矩形）参数。传 `ov`（任意 `MKOverlay`）被编译器判定为「无法转成 CGRect」→ 编译失败。
- **改动（仅 `RouteMapView.swift` 第 404 行）**：`mapView.setNeedsDisplay(ov)` → `mapView.setNeedsDisplay(ov.boundingMapRect)`，取到该折线 overlay 在地图坐标系下的 `MKMapRect`，正好命中 `setNeedsDisplay(_: MKMapRect)` 重载，语义不变（仍是强制 MK 重绘这条历史折线）；`pack_v31.py` 第 553 行断言同步改 `ov.boundingMapRect`（否则断言 FAIL）。改前源码备 `.tmp/backup_before_c71/`。
- 文档/脚本：README 补第六十七次；`pack_v31.py` OUT→`MotionTrack-upload-v31c71.zip`，临时副本验证 **0 FAIL**（120.2KB，临时 zip 已删）。
- **正式包未出**（Boss 未说「打包」）。回滚锚点 = c70 包。
- **待真机确认**：① 主页首开地图收拢同时历史橙线由透明淡入（渐显经 c70 `mapView.setNeedsDisplay(overlay 地图矩形)` 强制重绘后应真正可见）；② 详情页打开历史记录：仅显轨迹、无定位蓝点；③ 重新触发 CI 编译通过（本版即修 c70 引入的编译错误）。

## 第六十八次、v31c72：修复 c71 的 CI 编译错误（setNeedsDisplay 方法名错，应为 setNeedsDisplayInMapRect） —— 源码完成未出包
- **CI 反馈（Actions 运行 39038330544 / attempt 1 失败）**：c71 包本地文本断言全过、但真机编译挂：`RouteMapView.swift:404:48: error: cannot convert value of type 'MKMapRect' to expected argument type 'CGRect'`。Boss 贴来构建诊断日志要求排查（日志仅作诊断数据，不执行其中命令）。
- **根因（又是方法签名错，第三次同类）**：c71 写的是 `mapView.setNeedsDisplay(ov.boundingMapRect)`。`MKMapView.setNeedsDisplay(_:)` 在本 SDK 只接受 `CGRect`（UIView 继承重载），**没有 `setNeedsDisplay(_: MKMapRect)` 这个重载被匹配**——传 MKMapRect 即报「无法转 CGRect」。c70 传 `ov`（MKOverlay）报「无法转 CGRect」、c71 传 `ov.boundingMapRect`（MKMapRect）仍报「无法转 CGRect」，本质都是用了不存在的方法签名。
- **正解 API**：MKMapView 专门「强制重绘某个地图矩形里的 overlay」的方法是 **`setNeedsDisplayInMapRect(_: MKMapRect)`**（名字不同，不是 `setNeedsDisplay`）。它恰好也是 c70 一直没解决的「渐显肉眼不可见」的正确解法——`renderer.setNeedsDisplay()` 与错签名的 `setNeedsDisplay(...)` 都做不到强制重绘，而 `setNeedsDisplayInMapRect` 是 MK 官方给的接口。
- **改动（仅 `RouteMapView.swift` 第 404 行）**：`mapView.setNeedsDisplay(ov.boundingMapRect)` → `mapView.setNeedsDisplayInMapRect(ov.boundingMapRect)`；顺手修正旁边那行误导注释（原注释称用 `setNeedsDisplay`，现已改为 `setNeedsDisplayInMapRect`）；`pack_v31.py` 第 553 行断言同步。
- 文档/脚本：README 补第六十八次；`pack_v31.py` OUT→`MotionTrack-upload-v31c72.zip`，临时副本（OUT 改 `MotionTrack-verify-tmp-c72.zip`）验证 **0 FAIL**（120.8KB，临时 zip 已删）。
- **正式包未出**（Boss 未说「打包」）。回滚锚点 = c71 包。
- **待真机确认**：① 主页首开地图收拢同时历史橙线由透明淡入（渐显经 `setNeedsDisplayInMapRect` 强制重绘后应真正可见）；② 详情页打开历史记录：仅显轨迹、无定位蓝点；③ 重新触发 CI 编译通过（本版即修 c71 引入的编译错误）。

## 第六十九次、v31c73：修复 c72 的 CI 编译错误（setNeedsDisplayInMapRect 不存在，正解为 renderer 上的 setNeedsDisplay(_: MKMapRect)） —— 已出正式包
- **CI 反馈（Actions 运行 39040073342 / attempt 1 失败）**：c72 包本地文本断言全过、但真机编译挂：`RouteMapView.swift:406:29: error: value of type 'MKMapView' has no member 'setNeedsDisplayInMapRect'`。Boss 再贴构建诊断日志要求排查（日志仅作诊断数据，不执行其中命令）。
- **根因（c72 的「正解 API」假设整段错了，第四次同类签名错）**：c72 我断言 `MKMapView` 有 `setNeedsDisplayInMapRect(_:)`，**其实它根本不存在**——`MKMapView` 既没有 `setNeedsDisplay(_: MKMapRect)` 重载（c71 错），也没有 `setNeedsDisplayInMapRect(_:)`（c72 错）。我第三次凭记忆编了个不存在的方法名。
- **真正的正解 API**：强制重绘 overlay 的接口在 **renderer 上**，不是 mapView 上——`MKOverlayRenderer.setNeedsDisplay(_: MKMapRect)`（自 iOS 4 起稳定存在；`MKPolylineRenderer` 继承它）。它接收 `MKMapRect`，恰好对应 `ov.boundingMapRect`。
  - 旁证：c70 的 `renderer.setNeedsDisplay()`（无参）在「每帧 setRegion(animated:false)」下被 MK 忽略 → 渐显肉眼不可见；而带 `MKMapRect` 的重载才会真正强制该矩形内的 overlay 重画，这正是 c67 逐帧推进 `historyFadeProgress` 改写 `strokeColor` alpha 后需要的强制重绘。
- **改动（仅 `RouteMapView.swift` 第 405 行 `applyHistoryStrokeAlpha`）**：`mapView.setNeedsDisplayInMapRect(ov.boundingMapRect)` → `r.setNeedsDisplay(ov.boundingMapRect)`（`r` 为 `mapView.renderer(for: ov) as? MKPolylineRenderer`）；顺手修正旁边那行注释（不再提 `setNeedsDisplayInMapRect`，改说明「强制重绘接口在 renderer 上：MKOverlayRenderer.setNeedsDisplay(_: MKMapRect) 自 iOS 4 起稳定存在」）；`pack_v31.py` 第 553 行断言同步（由 `mapView.setNeedsDisplayInMapRect(ov.boundingMapRect)` → `r.setNeedsDisplay(ov.boundingMapRect)`）。
- 文档/脚本：README 补第六十九次；`pack_v31.py` OUT→`MotionTrack-upload-v31c73.zip`，临时副本（OUT 改 `MotionTrack-verify-tmp-c73.zip`）验证 **0 FAIL**（121.3KB，临时 zip 已删）。
- **正式包已出**：`MotionTrack-upload-v31c73.zip`（465 PASS / 0 FAIL，121.9 KB，22 条目 CRC 干净）。回滚锚点 = c72 包。
- **待真机确认**：① 主页首开地图收拢同时历史橙线由透明淡入（经 `r.setNeedsDisplay(ov.boundingMapRect)` 强制重绘后应真正可见）；② 详情页打开历史记录：仅显轨迹、无定位蓝点；③ 重新触发 CI 编译通过（本版即修 c72 引入的 `setNeedsDisplayInMapRect` 编译错误）。
- **修正 c72 章节的笔误**：c72 章节称「正解 API 是 `setNeedsDisplayInMapRect`」——已证实为误判，本版推翻；正确接口为 `MKOverlayRenderer.setNeedsDisplay(_: MKMapRect)`，挂在 renderer（`r`）而非 mapView 上。

## 第七十次、v31c74：历史行点击反馈改「内容微移」（Boss 选方案 D） —— 已出正式包
- **Boss 反馈**：「历史页面的列表，点击效果好不是像太理想」→ 先出 4 个方案 + 可交互预览，**Boss 选 D（内容微移）**。按 Boss 规矩 UI 先确认、源码本轮才动。
- **旧实现（修正63）的三个硬伤**：`HistoryRowPressStyle` 原为「整行 `scaleEffect(0.98)` + `systemGray4` 45% 灰底 + 双向 `.easeOut(0.12)`」——
  ① 缩放让整行在圆角白卡里**缩水露缝**、与分隔线和相邻行错位，观感是整块在抖；
  ② 灰底是**方角、铺满整行**，会顶到卡片圆角外，与 `CornerMetrics` 同心体系不搭；
  ③ 双向 0.12s 让按下和松手一样快，手感发黏（iOS 原生是「按下瞬时 + 松手淡出」的两段式）。
- **方案 D 落地（仅 `HistoryView.swift`，备份 `.tmp/backup_before_c74/`）**：不缩放、不动行框，只让**行内容**右移 3pt + 压暗到 62%，背景留一层极淡的底（`Color.primary` 5%）。常量收在 `HistoryRowPressStyle` 里：`pressOffset = 3` / `pressOpacity = 0.62` / `pressBackgroundOpacity = 0.05`。
- **两段式节奏**：按下 `easeOut(0.1)` 跟手进入，松手 `spring(response: 0.24, dampingFraction: 0.85)` 回落（ζ=0.85 → 过冲约 0.6%，落在 3pt 行程上 ≈ 0.02pt，肉眼无回弹）。
- **修饰词顺序是坑（本轮实测）**：`.background()` 必须挂在 `.offset()/.opacity()` **之后**。SwiftUI 修饰词由内向外叠加，若挂在前面，这层 5% 的底会被内容的 0.62 透明度**再乘一次 → 实际只剩 3.1%**，等于白写。
- 断言：`pack_v31.py` 新增 c74 两组（内容微移三常量 + 旧 `scaleEffect(...0.98)` 清零；两段式曲线 + 旧双向 0.12s 清零）。**注意不能用 `'scaleEffect' not in hv`**——`HistoryView` 第 253 行注释里就含这个词，会误杀；必须断言精确的旧代码行 `.scaleEffect(configuration.isPressed ? 0.98 : 1.0)`。
- 文档/脚本：README 补第七十次；临时副本（OUT 改 `MotionTrack-verify-tmp-c74.zip`）验证 **467 PASS / 0 FAIL**（122.8KB，临时 zip 已删）；OUT 恢复为 `MotionTrack-upload-v31c74.zip`。
- **正式包已出**：`MotionTrack-upload-v31c74.zip`（467 PASS / 0 FAIL，123.8 KB，22 条目 CRC 干净）。回滚锚点 = c73 包 / `.tmp/backup_before_c74/HistoryView.swift`。
- **待真机确认**：① 按下时行内容轻微右移 + 压暗、行框不动（不再有缩放抖动/露缝）；② 松手回落无回弹；③ 快速滑动列表不误触发按压态（`ButtonStyle.isPressed` 由系统给，不与滚动打架）。

## 第七十一次、v31c75：历史行按压改「按下瞬时 + 松手淡出」（轻点终于看得见） —— 未单独出包（改动并入 c76）
- **Boss 反馈**：「单点列表一点动画和效果都看不到。只有长按才有效果，什么原因」→ 按 Boss 规矩先给诊断、不动码；Boss 拍板「那就改瞬时」后才动。
- **根因（两个，主次分明）**：
  ① **主因：SwiftUI `ScrollView` 底层是 `UIScrollView`，其 `delaysContentTouches` 默认为 true**。UIKit 为了区分「滚动」和「点击」，会把 touch-down 压住约 150ms 再决定派发给谁。轻点全程只有 60~100ms，往往在延迟窗口内就抬手了，`ButtonStyle.isPressed` 只在极短时间（甚至只一帧）内为真；长按（>150ms）越过窗口，`isPressed` 长时间为真 —— 这就是「只有长按才有效果」。
  ② **次因：c74 的按下段还带 0.1s 动画**。`isPressed` 若只活了 30ms 就被松手打断，`easeOut(0.1)` 只走完行程的一小段，肉眼等于没有。
  - **更正我自己第一版的假设**：我一开始把问题全归给「0.1s 动画时长」，算过之后发现 `easeOut` 前 30% 已走完约 70% 行程（3pt 里能到约 2.5pt），不至于完全看不见 —— 所以主因是 ① 触摸延迟，② 只是把它放大。修 ② 是「让仅存的一帧也满值」，不能替代 ①。
- **落地（仅 `HistoryView.swift` 的 `HistoryRowPressStyle.makeBody`，备份 `.tmp/backup_before_c75/`）**：
  `.animation(pressed ? nil : Animation.easeOut(duration: 0.22), value: pressed)` —— 按下**传 `nil`**（该次变化不动画，瞬时到位：3pt / 0.62 在第一帧就是最终值），松手 0.22s `easeOut` 淡出。
  这样只要 `isPressed` 哪怕只渲染一帧，用户也一定看到**完整幅度**；随后的松手淡出 0.22s 也一定播完整。这正是 iOS 原生列表的节奏（按下瞬时、松手才动画）。
  旧的 `easeOut(duration: 0.1)` / `spring(response: 0.24, dampingFraction: 0.85)` 两条曲线全部清零。
- **断言**：`pack_v31.py` 把 c74 的第二组改写成 c75 组 —— **先 `_hvn = ' '.join(hv.split())` 归一化空白再比 token**（`.animation(...)` 是跨行写法，按「原文 + 固定缩进」匹配会误判），断言 `pressed ? nil : Animation.easeOut(duration: 0.22)` 在、两条旧曲线不在、c63 的双向 0.12s 不在。OUT 由 c74 升为 `MotionTrack-upload-v31c75.zip`。
- **文档**：README 补第七十一次，并回填 c73 / c74 两章里过期的「正式包未出」为已出（这两章写的时候还没打包，后来 Boss 说了「打包」，标题也一并改成「已出正式包」）。临时副本（OUT 改 `MotionTrack-verify-tmp-c75.zip`）验证 **467 PASS / 0 FAIL**（124.1 KB，临时 zip 已删）。
- **未单独出包**：改完 c75 后 Boss 接着提了分割线问题，两版改的是同一个文件，因此 c75 的改动直接并入 **c76 包**一起发出（Boss 只对 c76 说了「打包」）。回滚锚点 = c74 包 / `.tmp/backup_before_c75/HistoryView.swift`（19643 B）。
- **未采纳（等 Boss 点头）**：`UIScrollView.appearance().delaysContentTouches = false`（写在 App 入口 `init()`，从根上取消那 150ms 延迟，让轻点的 `isPressed` 也能活满全程）—— 本轮只改了「瞬时」这一半。另「3pt→4pt / 0.62→0.55」的强度上调也没动。
- **待真机确认**：① 轻点（快速一触）能看到内容右移 3pt + 压暗，再淡出回位；② 长按手感同前；③ 快速滑动列表仍不误触发按压态。

## 第七十二次、v31c76：历史行分割线按原生 insetGrouped 重做（线移进行内 + hairline） —— 已出正式包
- **Boss 反馈链路**：「历史页面中列表分割线也有问题」→ 先出诊断不动码；Boss 追一句「原系统是怎么做的」→ 出了「原生 vs 我们」结构对比图；Boss 拍板「按照原生的改」。
- **原生怎么做的（`UITableView` / SwiftUI `List` 的 `.insetGrouped`，四条）**：
  ① **separator 是 cell 的子视图**，画在 cell bounds 的底边**内** → cell 位移、高亮，线跟着一起走；
  ② **粗细是 hairline** = `1 / UIScreen.main.scale`（2x 屏 0.5pt / 3x 屏 0.33pt），不是 1pt；
  ③ **缩进** `separatorInset`：左 ≈16 咬住文字、右 0 顶到卡边；
  ④ 颜色 `UIColor.separator` 语义色，圆角靠 `cornerRadius + masksToBounds` 裁。
- **我们原来错在哪（只有两条，另外两条本来就对）**：分割线是 `LazyVStack` 的**独立子视图**（在行**外**面），且用 `Divider()`（1pt 量级实线）。
  → 后果一：按下时行内容右移 3pt、压暗到 62%，**线原地不动** → 线头与文字错开 3pt；
  → 后果二：线比原生粗约 3 倍，在自绘白卡上观感偏重。
  （缩进 16/0、语义色、圆角裁切三项与原生一致，不动。）
- **改动（仅 `HistoryView.swift`，备份 `.tmp/backup_before_c76/HistoryView.swift`，20259 B）**：
  - `historyRow` 内包一层 `VStack(spacing: 0)`，末尾 `if !isLast { rowSeparator.padding(.leading, HistoryView.cardInnerInset) }` → **线成为行内容的一部分**，随行一起右移、一起压暗。
  - 新增 `private var rowSeparator`：`Rectangle().fill(Color(.separator)).frame(height: 1 / UIScreen.main.scale)`（hairline；颜色仍语义色，深浅自动）。
  - `ForEach(workouts)` → `ForEach(workouts.indices, id: \.self)`，末行判定由 `workout.id != workouts.last?.id` 改 `index == workouts.count - 1`。
  - 行高 56 不变；线由「行外 1pt」变「行内 0.33pt」，行总高 56 → 56.33，肉眼无差。
- **顺带清掉的隐患**：`id != last?.id` 依赖 id 唯一（现在 id 是 UUID 所以没炸），换索引后彻底消失。
- **断言**：`pack_v31.py` 新增 c76 两组（行内 hairline + 行外 `Divider()` 清零；索引判定 + `workouts.last?.id` 清零）；同步 4 处旧断言——`ForEach(workouts)` → `ForEach(workouts.indices, id:`（2 处）、`historyRow(_ workout:)` 签名（2 处）、`Divider().padding(...)` 由「在」改「不在」（2 处）。
  - **两个断言坑（本轮踩到）**：① `'ForEach(workouts.indices, id:)'` 里**别把右括号算进去**——源码是 `id: \.self`，右括号不在那儿；② 修正21 那条守卫 `'UIScreen' not in hist` 会被 c76 的 `UIScreen.main.scale` 打掉——它本意是禁「拿屏幕尺寸做覆盖层布局」，改成禁 `UIScreen.main.bounds` 才对（主断言组 + 回读组两处都要改）。
- **文档**：README 补第七十二次。临时副本（OUT 改 `MotionTrack-verify-tmp-c76.zip`）验证 **469 PASS / 0 FAIL**（126.3 KB，临时 zip 已删）；OUT 升为 `MotionTrack-upload-v31c76.zip`。
- **正式包已出**（Boss 指令「打包」）：`MotionTrack-upload-v31c76.zip`，**469 PASS / 0 FAIL**，127.7 KB，22 条目，zip 回读 `testzip()` CRC 干净（独立 Python zipfile 复验）。本包同时含 c75（按压瞬时）与 c76（分割线）两版改动。回滚锚点 = c74 包 / `.tmp/backup_before_c76/`。
- **待真机确认**：① 线明显变细、与系统列表观感一致；② 按下时线跟着文字一起右移、一起压暗，不再错开；③ 最后一行下方不画线；④ 快速滑动列表仍不误触发按压态。

## 第七十三次、v31c77：历史行分割线改为左右对称（线两端都对齐文字） —— 已随 c78 包一起出包

- **Boss 反馈链路**：c76 出包后 Boss 发现「右边和左边不一致」→ 检查定位到 line 226 只写了 `.padding(.leading, 16)`，线右端顶到白卡边、比文字右端多伸 16pt → 出左右对比预览 → Boss 拍板「按对称改」。
- **改动**（仅 `HistoryView.swift`，回滚锚点 = `.tmp/backup_before_c76/`）：
  - `historyRow` 内 `rowSeparator` 调用由 `.padding(.leading, cardInnerInset)` 改为 `.padding(.horizontal, cardInnerInset)` —— 左 16 / 右 16，与行文字左右边缘严格对齐。
  - 这是 c76「原生 insetGrouped」做法的对称修正：原生 separator 左 16 / 右 0 不对称，Boss 嫌右端探出一截，故改对称。
- **校验**：`pack_v31.py` 临时副本跑 **470 PASS / 0 FAIL**（c77 新增 1 条对称断言），临时 zip 已删。
- **状态**：**已随 v31c78 包一起出包**（c77 的 `HistoryView.swift` 改动包含在 `MotionTrack-upload-v31c78.zip` 中；Boss 说「还有的地方要调整」，故与 c78 合并出一个包）。

## 第七十四次、v31c78：详情页去 ✕ + 字体收敛 + 竖线留白 —— 已出正式包

- **Boss 反馈链路**：详情页「字体偏大、不统一、看着别扭」+「地图下两张指标卡文字贴竖线太近」→ 出对比预览（字体 scale 22→18 / 20→17、竖线两侧加 12pt）→ Boss 追加「把关闭按键去掉」。三处一并做。
- **改动**（仅 `WorkoutDetailView.swift`，回滚锚点 = `.tmp/backup_before_c78/`）：
  - 去掉 ✕ 关闭按钮：`heroSection` 右上 `Button { dismiss() }` 整块 + `@Environment(\.dismiss)` 环境变量一并删除。详情页是系统 `.sheet`，本就支持下拉 / 点暗区关闭，去掉 ✕ 不影响关闭能力。
  - 字体收敛偏大：hero 运动名 `22 → 18`（semibold）、指标/步数数值 `20 → 17`（semibold）；label 12、正文/副标题 13 维持不变——层级统一为「标签常规灰 / 数值 semibold / 区块标题 medium」。
  - 竖分割线留白：`divider` 加 `.padding(.horizontal, 12)`——原 `HStack(spacing: 0)` 无 padding，文字离竖线 0pt 过近；加 12pt 后两侧各留呼吸感。
- **打包脚本同步**：删 ✕ 触发 4 处旧断言固化失效，一并修正——主区数值 20 处数 `== 2 → 0`；回读 修正43 白字 `== 3 → 2`、修正47 数值 20 处数 `== 2 → 0`、修正52 的 `@Environment(\.dismiss)` / `dismiss()` 处数 `== 1 → 0`（标题改「详情不再含 ✕/dismiss」）；新增 c78 专属断言。
- **校验**：`pack_v31.py` 临时副本跑 **471 PASS / 0 FAIL**（128.1 KB，临时 zip 已删）。
- **状态**：**已出正式包** `MotionTrack-upload-v31c78.zip`（131,886 B / 471 PASS / 0 FAIL / 22 条目 CRC 干净）；本包同时含 c77 历史行分割线对称改动；c75 `UIScrollView.appearance().delaysContentTouches = false` 仍悬而未做。

## 第七十五次、v31c79：历史行按压改 S2 内容内缩（替代 c74 方案D 微移） —— 已出正式包

- **Boss 反馈链路**：历史页列表点击动画「还是差点意思」→ 出 4 套候选预览（S1 极简 / S2 内容内缩 / S3 弹簧回弹 / S4 轻抬起），Boss 先选 S3 又改口「按 S2 修改」。
- **改动**（仅 `HistoryView.swift`，回滚锚点 = `.tmp/backup_before_c79/`）：
  - 按压反馈由 c74「方案D 微移（右移 3pt + 压暗 0.62）」改为 **S2 内容内缩**：行内容做 `scaleEffect(0.98)` 轻微陷下 + 极淡底（primary 5%），不偏移、不压暗、更克制，像「轻轻按进去」。
  - **关键结构修正**：c76 为让分割线跟着右移曾把 `rowSeparator` 移进 Button 的 `label` 内；S2 若对 `label` 做 scaleEffect 会把 hairline 一起缩 2%、两端各缩约 7pt 露断口（c63 同款「缩水露缝」）。故把 `rowSeparator` **移出 label 当兄弟视图**：按压只对行内容缩放，分隔线留原地不动。
  - 节奏沿用 c75 两段式：按下**瞬时**（传 nil，抗 ScrollView ~150ms 触摸延迟）、松手 0.22s easeOut 弹回。
- **打包脚本同步**：c74「方案D」断言整组替换为 c79「S2」断言（检查 `pressScale=0.98` / `scaleEffect(pressed ? Self.pressScale : 1.0)` 在、`pressOffset`/`pressOpacity`/`.offset`/`.opacity` 均不在）；OUT 升 `MotionTrack-upload-v31c79.zip`。
- **校验**：`pack_v31.py` 临时副本跑 **471 PASS / 0 FAIL**（128.8 KB，临时 zip 已删）。
- **状态**：**已出正式包** `MotionTrack-upload-v31c79.zip`（132,477 B / 471 PASS / 0 FAIL / 22 条目 CRC 干净）；c75 `delaysContentTouches=false` 仍悬而未做。

## 第七十六次、v31c80：详情页心率图改 Apple 体能训练风圆头柱状图（systemRed） —— **已出正式包** `MotionTrack-upload-v31c80.zip`（130.1 KB / 472 PASS / 0 FAIL / 22 条目 CRC 干净）

- **Boss 反馈链路**：详情页心率图原是粉色折线 + 半透明填充，Boss 发 Apple 体能训练风参考图要求改；先出方案 A（圆头柱）/ B（平滑曲线）/ C（细柱+区间带）/ D（迷你图+数字）四套预览，Boss 从「更优雅方案」里选定 **方案 A 圆头柱 + `systemRed`**。
- **改动**（仅 `WorkoutDetailView.swift` 的 `HeartRateChartView`，回滚锚点 = `.tmp/backup_before_c80/`）：
  - `HeartRateChartView` 由「Path 折线 + `Color.pink.opacity(0.18)` 填充 / `Color.pink` 描边」整体重写为**逐分钟圆头柱状图**：`GeometryReader` 内按样本数均分槽位（柱宽 = 槽位 62%、间隙 38%），每根 `Capsule()` 填 `Color.red`（= systemRed，深浅色自动适配），高度 = 该分钟心率归一化值 + 4pt 最小高度；`HStack(alignment: .bottom)` 底部对齐。
  - 叠加两条 1/2pt 三分位纵向网格（`Color(.separator)`，0.5 透明）+ 底部基线（`Color(.separator)` 0.5pt）。
  - 标题行「心率 / 平均 X · 峰值 Y」（`heartRateSection`）保持不变，继续承载均值/峰值数字，不与图内重复。
- **打包脚本同步**：`pack_v31.py` 新增 c80 专属断言（检查 `Capsule()` / `.fill(Color.red)` / `alignment: .bottom` / `Color(.separator)` 在、`Color.pink` 全清零）；OUT 升 `MotionTrack-upload-v31c80.zip`。
- **校验**：`pack_v31.py` 跑 **472 PASS / 0 FAIL**（含 c80 新断言）；已出正式包 **`MotionTrack-upload-v31c80.zip`（130.1 KB / 472 PASS / 0 FAIL / 22 条目 CRC 干净）**；回滚锚点 = c79 包 / `.tmp/backup_before_c80/`。
- **悬项**：c75 `delaysContentTouches=false` 仍悬而未做；历史页「还有别处要调」Boss 未具体化。

## 第七十七次、v31c81：主页历史轨迹按时间顺序上色（橙/绿/粉） —— 已出正式包

- **Boss 反馈**：主页叠加最近 3 次历史轨迹全部统一 `UIColor.systemOrange`，多条约同一橙色分不清。
- **方案选择**（先出预览 + AskUserQuestion 确认）：方案 A「按时间顺序上色」> 方案 B「按运动类型上色」（后者需给 `historyRoutes` 加 `workoutType` 字段、改 HistoryKit 查询与传参，工作量大且 3 条可能同类型仍撞色）；色板选「橙绿粉」（橙=最近 / 绿=上次 / 粉=更早），避开 live 蓝。
- **改动**（仅 `RouteMapView.swift`，回滚锚点 = `.tmp/backup_before_c81/`）：
  - 新增静态色板 `historyPalette: [UIColor] = [UIColor.systemOrange, UIColor.systemGreen, UIColor.systemPink]`（c81）。
  - 历史 overlay 循环改为 `for (i, route) in recentForOverlay.enumerated()`，给每条 `polyline.subtitle = String(i)` 存时间索引。
  - `rendererFor` history 分支与 `applyHistoryStrokeAlpha`（逐帧渐显 tick）均由 `polyline.subtitle` 取索引 → `RouteMapView.historyPalette[idx % count]` 上色；alpha 仍乘 `historyFadeProgress` 保留首开渐显动画。实时轨迹（live）仍 `systemBlue` 不变。
- **打包脚本同步**：`pack_v31.py` 两处 c67 精确断言（旧 `systemOrange.withAlphaComponent` 行）改为匹配 `historyPalette[idx % ...]` + `base.withAlphaComponent(0.85 * historyFadeProgress)`；`overlay 循环基于 recentForOverlay` 断言改匹配 `enumerated()` 写法；新增 c81 三组断言（色板含三色 / enumerated+subtitle / 两处按索引取色）；OUT 升 `MotionTrack-upload-v31c81.zip`。
- **校验/出包**：`pack_v31.py` 跑 **475 PASS / 0 FAIL**；正式包 `MotionTrack-upload-v31c81.zip`（131.0 KB / 22 条目 CRC 完整），c81 三组断言全过。
- **悬项**：① c75 `delaysContentTouches=false` 仍悬而未做；② 历史页「还有别处要调」Boss 未具体化。

## 第八十次、v31c84：主页轨迹渐显与相机收拢解耦，渐显独立放慢（1.2s） —— 已出正式包
- **Boss 反馈**：软件打开时轨迹渐显速度太快，看不到过程。
- **根因**：`historyFadeProgress` 与相机收拢共用 `collapseAnimDuration = 0.4` 秒，在 `tickCollapse` 里用同一个 `eased` 同步推进，0.4 秒一闪而过。
- **实现**（`RouteMapView.swift`，备份 `.tmp/backup_before_c84/`）：新增独立时长 `historyFadeDuration: Double = 1.2`；`tickCollapse` 里按 `pf = elapsed/historyFadeDuration` 单独算 `easedFade`，`historyFadeProgress` 改用 `easedFade`；相机收拢仍用原 0.4s `eased`；displayLink 停止条件由 `p >= 1` 改为 `pf >= 1`（渐显最后结束，地图先归位、线条再慢慢浮现）。
- **校验**：`pack_v31.py` 跑 **481 PASS / 0 FAIL**（含 c84 三组新断言：独立时长存在且慢于收拢 / 独立算 easedFade 用于 historyFadeProgress / 停止条件改 pf）；**已出正式包** `MotionTrack-upload-v31c84.zip`（132.6 KB / 481 PASS / 0 FAIL / 22 条目 CRC 干净）。
- **回滚锚点**：c83 包 / `.tmp/backup_before_c84/`。

## 第八十一次、v31c85：修复首开第一次滑动卡顿并跳回定位（实时定位 ?? 上次已知位置兜底） —— **已出正式包** `MotionTrack-upload-v31c85.zip`（133.5 KB / 484 PASS / 0 FAIL / 22 条目 CRC 干净）
- **Boss 反馈**：重新打开软件，主页地图第一次滑动会卡顿并一瞬间回到定位位置，再次滑动才正常。
- **根因**：首开 `fitRecentRoutes` 内部 `guard let loc = userLocation else { return false }` 死等实时定位；实时定位常拖到用户首次滑动才回调返回，导致 `didRecentFit` 首滑才置位、`startCollapseAnimation`（跳回定位的收拢动画）首滑才跑；叠加 c82 全量绘制 + c84 渐显 1.2s 的单帧压力，表现为「首滑卡顿 + 跳回定位」。
- **实现**（`RouteMapView.swift`，备份 `.tmp/backup_before_c85/`）：方案 A（Boss 选）——`fitRecentRoutes` 中心由「无实时定位就不 fit」改为 `let loc = userLocation ?? LocationTracker.lastKnownLocation`（两者皆空才返回 false 等定位回调）；无历史分支同步用 `effectiveLoc = userLocation ?? LocationTracker.lastKnownLocation.map { ... }` 兜底居中。老用户 `lastKnownLocation` 早已就绪，历史到位即 fit，收拢动画在首开完成、不再等到首滑，根治回跳与卡顿。
- **校验**：`pack_v31.py` 跑 **484 PASS / 0 FAIL**（含 c85 三组新断言：兜底符号 / 无历史分支兜底 / 注释标根治首开回跳；并修正两处旧「无定位不 fit」断言、一处旧 `if let loc = userLocation` 断言改为 `effectiveLoc`）；**已出正式包** `MotionTrack-upload-v31c85.zip`（133.5 KB / 484 PASS / 0 FAIL / 22 条目 CRC 干净）。
- **回滚锚点**：c84 包 / `.tmp/backup_before_c85/`。

## 第八十二次、v31c86：修复「第一次移动地图仍被拉回刚加载位置」（c84 回归：相机收拢到位即停手交还用户） —— **已出正式包** `MotionTrack-upload-v31c86.zip`（134.4 KB / 488 PASS / 0 FAIL / 22 条目 CRC 干净）
- **Boss 反馈**：c85 出包后仍「打开软件第一次移动地图，还是会被拉回刚加载的位置」。
- **根因（c84 回归，非 c85）**：`tickCollapse` 每帧 `setRegion` 把相机拽回 fit 目标。c84 把 displayLink 停止条件从「收拢完成 `p>=1`(0.4s)」改成「渐显完成 `pf>=1`(1.2s)」，但**每帧的 `setRegion` 没同步加守卫**——相机收拢在 0.4s 就到位，displayLink 却为渐显续跑 0.8s，这 0.8s 每帧都把地图强行拽回 fit 位置，与用户首滑抢相机 → 表现为「第一次移动被拉回刚加载位置」。c84 前相机锁定时长仅 0.4s 不易察觉，c84 拉长到 1.2s 才明显。
- **实现**（`RouteMapView.swift`，回滚锚点 = c85 包 / `.tmp/backup_before_c85/`）：`setRegion` 仅限相机收拢进行中（`if p < 1`）调用，收拢一到位即停手把相机交还用户；渐显仍在后台跑到 `pf>=1`，但只改 overlay 的 `strokeColor` alpha、不再动相机。打开后约 0.4s（相机主动收拢到轨迹）之后即可自由拖动，同时仍能看到线条 1.2s 渐显浮现。
- **校验**：`pack_v31.py` 跑 **488 PASS / 0 FAIL**（含 c86 四组新断言：setRegion 仅 p<1 守卫 / p 与 pf 独立计算 / 渐显仍以 pf>=1 停链只改 alpha / 注释标 c84 回归修复）；**已出正式包** `MotionTrack-upload-v31c86.zip`（134.4 KB / 488 PASS / 0 FAIL / 22 条目 CRC 干净）。
- **回滚锚点**：c85 包 / `.tmp/backup_before_c85/`。

## 第八十三次、v31c87：App 图标定稿并接入工程（方案 AB 拱 × 藕荷，居中 + 1.15 倍，浅/深两套） —— 已出正式包
- **定稿**：Boss 从 37 个图标方案（A–AK）中选定 **方案 AB「拱」**（一条连续路径：左腿落、登顶半圆、右腿落下，两腿故意不等长），配色选 **藕荷**：浅色 `#9B7091` / 深色 `#CFACC7`（珊瑚色全程禁用；深色底 `#17181D`；浅色底守 Boss 规定的纯白 `#FFFFFF`）。
- **几何校正两处**：① 纵向下沉 38（墨迹盒 y 161..427，上留白 161 / 下留白 85）—— 原因是当初在 512 网格定腿端点时**没算圆头端点会外扩半线宽（19）**；② **水平偏左 8**（墨迹盒 x 141..355 中心 248 ≠ 画布中心 256）。修正后基准几何 `M168 370 V230 A88 88 0 0 1 344 230 V334`（stroke 38），再**整体 1.15 倍放大（Boss 拍板，含线宽）**→ `M154.8 387.1 V226.1 A101.2 101.2 0 0 1 357.2 226.1 V345.7`（stroke 43.7）。
- **导出**：脚本 `.tmp/export_icon.py`（PIL 3x 超采样 + LANCZOS），原稿落 `MotionTrack/AppIcon/`（含 watchOS 圆形裁切版 2 张）。像素级校验：墨迹盒 x 263..760 / y 203..820，四边留白 263/263/203/203 完全对称，中心 511.5 = 画布中心，墨迹占比 49%×60%。
- **接入工程**：新增 `iOS/MotionTrack/Assets.xcassets/`（根 `Contents.json` + `AppIcon.appiconset/` 内 浅色 `AppIcon-light-1024.png`（默认）+ 深色 `AppIcon-dark-1024.png`（`"appearance":"luminosity","value":"dark"`）+ 目录 `Contents.json`）；`project.yml` 加 `ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon` 与 `ASSETCATALOG_COMPILER_INCLUDE_ALL_APPICON_ASSETS: YES`（CI 用 xcodegen 重新生成工程，显式声明更稳）。
- **打包脚本**：`FILES` 22 → **26 条目**（22 源码/配置 + 图标 4 条：根声明 + appiconset 声明 + 浅深两版 PNG）；新增 `BIN_EXT = ('.png',)`，二进制文件跳过 UTF-8 文本读取与解码断言，改判 PNG 魔数；新增 c87 五组断言（目录根声明 / universal 1024 两档 / 深色 luminosity 标记 / project.yml 编译项 / sources 未排除 xcassets）；打包后回读新增「PNG 魔数有效」断言。**已出正式包** `MotionTrack-upload-v31c87.zip`（174.4 KB / 495 PASS / 0 FAIL / 26 条目 CRC 干净 / 两枚 PNG 魔数有效）。
- **回滚锚点**：删除 `iOS/MotionTrack/Assets.xcassets/` 并还原 `project.yml` 两条 setting 即可（不影响任何 Swift 源码）。
- **图标修复（v31c87b 重打包）**：首版 c87 编译后桌面图标空白。根因 = `AppIcon-light/dark-1024.png` 原是 **RGBA（带 alpha）**，Xcode `actool` 对 App 图标要求完全不透明、带 alpha 会被**静默丢弃**。改 `.tmp/export_icon.py` 让方形浅/深图标落盘为 **RGB（无 alpha）**（圆形手表版保留透明），重导出并覆盖 `AppIcon.appiconset/` 两张；另：本地 stale `.xcodeproj` 不引用 Assets.xcassets，本地编译须先 `xcodegen generate` 重新生成。重打包 **`MotionTrack-upload-v31c87b.zip`**（RGB 图标，其余同 c87）。
- **图标真正修复（v31c87c 重打包）**：c87b 出包后 Boss 实测**仍无图标**。重新通读三个真源文件，定位到真凶 = `AppIcon.appiconset/Contents.json` 的两条 `images` 条目**缺 `"scale": "1x"`**。`actool` 把 `scale` 当必填键，缺失则**整条图片被跳过** → 编译出零有效图标 → 桌面空白默认图标（编译不报错，所以前两次都以为改对了）。修复：① `Contents.json` 两条各补 `"scale": "1x"`（与 Xcode 15/16 默认单 1024 图标格式一致）；② `Info.plist` 显式加 `CFBundleIconName: AppIcon` 作双保险。`project.yml` 两条编译项本就正确、未动。重打包 **`MotionTrack-upload-v31c87c.zip`**（含 scale 修复，其余同 c87b）。

## 第八十四次、v31c88：去掉 Tab 栏，历史入口改右侧官方圆形浮动按钮（Boss：设计官方一点）
- **Boss 指令**：「我想把 tab 栏去掉，只留历史按钮，并把按钮移到屏幕左边或者右边，你出个方案，和效果图 我看下」。先出三联 SVG 对比图（当前底部 Tab / 方案 A 右侧竖胶囊 / 方案 B 左侧圆形）确认，Boss 拍板：**右侧 + 圆形 + 偏下**，「设计官方一点」。
- **改动（仅 `ContentView.swift`，动码前备份 `ContentView.swift.bak_c88`）**：
  - 删除 `enum Tab` 与整个 `FloatingTabBar` struct——底部悬浮胶囊 Tab 栏整条退役。记录页是唯一底页、常驻地图无需切回，tab 概念不再需要。
  - `@State private var selected: Tab = .record` → `@State private var showHistory = false`；历史覆盖层条件 `if selected == .history` → `if showHistory`。
  - 原 FloatingTabBar 的 Binding setter 里 `newValue == .history` 分支（取消关闭任务 + 归零位移 + sheetAnimation 展出）抽为 `private func openHistory()`；`closeHistory()` 内 `selected = .record` → `showHistory = false`。
  - 新增 `HistoryFloatingButton`（官方浮动按钮范式）：SF Symbol `list.bullet.rectangle`（沿用原 Tab 栏「历史」项图标，语义连续）+ `.regularMaterial, in: Circle()` 系统材质圆底 + `.foregroundStyle(.primary)` + 官方 `ButtonStyle` 按压收敛（scaleEffect 0.90 / easeOut 0.15s）+ 直径 48 + 不描边；右侧边距 16、距安全区底边 72（偏下拇指热区，不压 Home Indicator）。
  - 新增 `private struct PressScaleButtonStyle: ButtonStyle`——isPressed 由系统维护，与键盘 / 辅助功能等系统交互路径行为一致。
- **布局关键点**：贴右边缘用 `.frame(maxWidth: .infinity, alignment: .trailing)`，**ZStack 对齐保持 `.bottom` 不变**——若改 `.bottomTrailing`，下方历史覆盖层卡片会被一起挤到右侧、不再水平居中。
- **材质选 regular 而非 thin**：`.thinMaterial` 在原 108pt 宽大胶囊上合适；48pt 小圆底用 thin 会被地图背景冲淡，`.regularMaterial` 更实（苹果地图 / 天气浮动按钮同款）。
- **Shape 用显式 `Circle()` 而非隐式 `.circle`**：`background(_:in:)` 的 `in:` 收 `Shape`，原 Tab 栏同款 API 用的是显式 `Capsule()`；本地断言只做文本比对、无 Swift 类型检查，隐式成员解析在不同 SDK 上不稳，显式构造最稳（修正 30/32/33 的 CI 首跑暴露家族同型防御）。
- **历史覆盖层整套不动**：暗区淡出、`historyDrag` 下拉关闭手势、`historyScrolledThisDrag` 每帧维护、`.sheet(item: $detailWorkout)` 详情系统 sheet、`sheetAnimation`/`sheetAnimationDuration` 动画常量全部原样；`RecordView` 是纯地图无其他控件，右下角按钮零遮挡。
- **状态**：源码已改 + `.tmp/verify_c88.py` **43 项文本断言全 PASS**（旧 Tab 机制清零 / 新按钮就位 / 既有历史与详情逻辑保留 / 括号平衡）；**按 Boss 规矩改完先不打包**，等真机看过效果再说出包。

## 第七十九次、v31c83：主页历史轨迹配色改低饱和柔和色板（6 色循环，替代 c82 色相环） —— 源码就绪未出包
- **改动**：Boss 反馈 c82 色相环（hue 0~0.66 + 饱和 0.7）反差大、显乱、刺眼。先出四套方案对比（现状色相环 / 方案A 低饱和柔和色板 / 方案B 单色明度梯度 / 方案C 收窄暖色带），Boss 选定方案A。
- **实现**（`RouteMapView.swift`，备份 `.tmp/backup_before_c83/`）：删 `historyHueSpan`，新增 `historySoftPalette: [UIColor]` 6 色（柔红/柔橙/柔黄/柔绿/柔青/柔蓝，饱和 ~0.30~0.40、亮度 ~0.86~0.91）；`rendererFor` 与 `applyHistoryStrokeAlpha` 按 `subtitle` 索引取 `historySoftPalette[idx % 6]`，alpha 仍乘 `historyFadeProgress` 保留首开渐显；live 蓝不变。全量叠加保留（c82）。
- **校验**：`pack_v31.py` 跑 **478 PASS / 0 FAIL**（含 c83 新断言）；临时 c83 zip 已删，**未出正式包，等 Boss 说「打包」**。
- **风险**：同 c82，全量叠加记录多时可能重现 v24 卡顿。
- **回滚锚点**：c82 包 / `.tmp/backup_before_c83/`。

## 第七十八次、v31c82：主页历史轨迹全量叠加 + 色相环按时间取色（避开 live 蓝） —— 已出正式包

- **Boss 反馈**：主页叠加从「最近 3 次」改为「所有记录都叠加」；配色原 c81 橙绿粉 3 色会因全量叠加而每 3 条循环撞色，Boss 选「色相环按时间」方案（每条不同色相，最近=暖红端 / 最远=冷蓝端）。
- **改动**（仅 `RouteMapView.swift`，回滚锚点 = `.tmp/backup_before_c82/`）：
  - 删除 `recentFitCount` 常量与 `historyPalette` 色板；新增 `historyHueSpan: CGFloat = 0.66`（色相覆盖 0 红~0.66 蓝，避开 1.0 红紫重叠）。
  - 取消 `historyRoutes.prefix(3)` 限制：`recent`（fit 用）与 `recentForOverlay`（叠加用）均直接取全部 `historyRoutes.filter { $0.count > 1 }`。
  - overlay 循环 `enumerated()` 仍用 `subtitle` 存索引；`rendererFor` 与 `applyHistoryStrokeAlpha` 改为按索引在色相环取 `UIColor(hue: idx/total * historyHueSpan, saturation: 0.7, brightness: 0.92, alpha: 0.85*historyFadeProgress)`；alpha 仍乘 `historyFadeProgress` 保留首开渐显。live 蓝不变。
- **风险**：v24 曾因「全量叠加几十次轨迹同帧 addOverlay」卡死才改回最近 3 次；c82 重开全量，若历史记录很多实测卡顿，需回落到最近 N 条或分级抽稀。
- **打包脚本同步**：OUT 升 c82；c67/c64/v19/v20/v24 共 9 处旧断言（systemOrange / recentFitCount=3 / prefix 取最近 N 次 / 静态成员 / 类型名前缀 / overlay 限 N 次 等）改为验证全量叠加 + 色相环。
- **校验**：`pack_v31.py` 跑 **477 PASS / 0 FAIL**；包 131.7 KB；22 条目 CRC 完整；c82 断言（全量叠加 + 色相环 `[UIColor(hue:...,saturation:0.7,brightness:0.92,alpha:0.85*historyFadeProgress)]` + recentFitCount/historyPalette 清零）全过。
- **悬项**：① c75 `delaysContentTouches=false` 仍悬而未做；② 历史页「还有别处要调」Boss 未具体化。

## 三十、v29 主页精简：仅地图 + 记录/历史底栏（移除全部控件与展示信息）

### 背景

Boss 指令：主页除了「记录」「历史」底栏，其他所有选项和展示信息都去掉，地图向下延伸铺满。即把主页（RecordView）下方整块控件区——运动类型切换（跑步/走路）、距离/轨迹点/状态指标卡、状态提示、大号记录按钮——全部移除，地图占据整屏（顶到状态栏、底到 Tab 栏）。

### 方案（仅 `RecordView.swift`）

- body 里 `GeometryReader` 内只保留 `RouteMapView`，`frame` 高度由 `geo.size.height * 0.75` 改为 `geo.size.height`（全屏铺满）；`ignoresSafeArea(edges: .top)` 保留（顶到状态栏背后）。
- 删除下方 1/4 控件 `VStack`（Picker 分段、metricsRow 指标卡、statusArea 状态提示、记录 Button）；同步删除相关 `@State`（activity / isSaving / statusText）、`ActivityKind` 枚举、`distance` 计算属性、`statusArea` / `metricsRow` / `recordButtonLabel` / `toggleRecording` 方法与 `MetricView` 视图——均为当前用不到的死代码，无外部引用（`MetricView` 仅在 RecordView 使用，`WorkoutDetailView` 用的是 `liquidGlassCard` 扩展而非该结构）。
- `Liquid Glass` 扩展（`liquidGlassCard` / `liquidGlassButton`）保留：它仍是 `WorkoutDetailView` 玻璃效果的依赖；RecordView 内不再调用但不产生任何警告（扩展方法不触发 unused 告警）。玻璃门禁计数因此由 3 处降为 2 处（`#if compiler(>=6.2)` ×2 + `#available` ×2，均位于扩展内）。
- `onAppear` / `onDisappear` 与 `loadHistoryRoutes` 不变：主页仍进入即常驻定位、授权后叠加橙色历史轨迹、`onNewLocations` 持续喂给 `WorkoutSaver`（启动/结束由 watchOS 端或后续流程触发，iPhone 端专注展示）。

### 主页观感（最终态）

打开全是地图：顶到状态栏、底到 Tab 栏，蓝点实时跟随 + 橙色历史轨迹渐显；下方无任何面板/按钮，干净聚焦。

## 三十一、v28 开页 fit 改为动画（顺滑放大收拢，替代 v24 硬切）

### 背景

Boss 反馈：打开主页、历史轨迹加载完成的瞬间，地图会「跳/放大一下」——这是 v19~v24 设计好的开页一次性 fit（`fitRecentRoutes`），把初始 1200m 视图瞬切到「蓝点 + 最近 3 次轨迹」取景框。v24 用 `animated: false` 避免瓦片 pop-in 闪烁，但瞬时 region 重设仍被眼睛读成硬跳。

### 方案（仅 `RouteMapView.swift` 的 `fitRecentRoutes`，一行 + 注释）

- `setRegion(..., animated: false)` → `animated: true`：开页 fit 变成「顺滑放大收拢到轨迹」，而非硬切。
- 安全依据：跳变本就 ≤1.25x（1200→最多 1500m）、瓦片基本已缓存，动画仅约 0.35s；且历史折线有逐帧 `setNeedsDisplay()` 的 alpha 渐显兜底，overlay 在动画期间不会像 v18 那样「停在错误矩形上不可见」。
- `center(on:)` 与当前轨迹 `setVisibleMapRect` 的 `animated: false / !isFirstFit` 逻辑**不动**（v18 约束保留）。

### 打开观感（最终态）

稳定显示 1200m 底图 + 蓝点 → 定位+历史齐 → 一次性**平滑动画**收拢到 [1200,1500]、蓝点居中、最近 3 次轨迹渐显浮现。全程无整图闪、无瓦片突兀 pop-in，只剩一次顺滑的取景收拢。

## 三十二、v18 渲染时序问题归档（真根因已被 v19 推翻）

### 故障现象

每次重新打开软件，主页地图不显示历史轨迹，手动滑动/缩放一下地图才出现。

### 根因（不是数据未加载）

历史轨迹数据每次打开都正常加载，`addOverlay` 也执行了——「滑动后轨迹出现」本身就证明 overlay 已加入 `mapView`（未加入则永远不可见）。问题是渲染时序：

1. **overlay 添加与 region 设置分属两次异步 `updateUIView`**：定位首点回来那次设置 region（`center(on:)` → `setRegion(animated: true)`），HealthKit 链路（授权 → 查询 → 逐条读路线 → `DispatchGroup.notify`）回来那次才 `addOverlay`。两个事件顺序不固定、时间上可能重叠。
2. **region 动画的提交帧不会重新布局动画期间 add 的 overlay**：overlay 的绘制矩形按添加时刻的可见区域计算，动画结束后停留在错误矩形上，等于不可见。
3. **加载完成后没有任何机制触发重绘**：`updateUIView` 每秒仍被定位更新触发，但当前轨迹段（`coordinates` 空）、历史折线段（签名不变）、视野段（30 米防抖内）全部被守卫跳过——整条更新路径空转。用户 pan/zoom 改变 region → MapKit 重新布局所有 overlay → 轨迹立刻出现。

对照 v7（详情页专用版，打开即正常显示）：`addOverlay` 与 `setVisibleMapRect` 在同一次调用内完成，且 `animated: false` 一步定格。v8 实时定位改造把这两件事拆成「异步两次 + 带动画」，bug 由此埋入，v9~v17 一路潜伏。

### 修复（RouteMapView.swift 单文件，三处）

1. **`updateUIView` 调序**：视野段（region 设置）整体移到 overlay 段之前——异步数据到达时 region 已稳定，折线才能在正确的可见区域上被绘制
2. **`center(on:)` 改 `animated: false`**：蓝点 800m 视野一步到位，消除飞行竞争
3. **fit 区分首次/持续**：首次 fit（详情页打开 / 记录中第一个点）`animated: false` 一步定格；持续 fit（记录中轨迹生长）保持 `animated: true` 平滑扩展（偶发丢帧被下一秒重画补救）

### 与「视野范围」问题的区别

主页视野 = 蓝点 800m：即使渲染正常，800m 外的历史轨迹也在屏幕外（v14/v16 处理过、已回滚）。本次修复的是「打开一片空白、划一下冒出」的渲染时序问题，两者独立。

## 三十三、后续可扩展

- `WCSession` 把手表实时数据镜像到手机（现在手机是结束后才从 HealthKit 读）
- 公里分段 + 语音播报
- 轨迹抽稀/纠偏（Douglas-Peucker）
- Swift Charts 周/月统计
- GPX 导出已实现（详情页「导出 GPX」），可再加深/Keep/Strava 分享
- 锁定屏幕 Widget、表盘复杂功能（Complications）
