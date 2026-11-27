# MotionTrack — 手表 / 手机运动轨迹记录 App

记录走路、跑步等运动并绘制轨迹。双端原生：Apple Watch 独立 GPS 记录（数据写入 HealthKit），iPhone 展示历史轨迹与统计（MapKit），也可不戴手表独立记录。

技术栈：SwiftUI + HealthKit + CoreLocation + MapKit，无第三方依赖。iOS 15+ / watchOS 9+。

## 一、前置条件

1. **必须 Mac**（macOS 13+ / Xcode 15+）编译。无 Mac 用下方「云构建」方案；Windows 无可行本地替代。
2. **真机调试**：模拟器没有 GPS 轨迹和心率。免费 Apple ID 可装真机（签名 7 天有效），上架需 $99/年开发者账号。
3. Bundle ID 默认占位 `com.boss.motiontrack`，上架前替换。

## 二、目录结构

```
MotionTrack/
├── iOS/MotionTrack/                   # iPhone App（target: MotionTrack）
│   ├── MotionTrackApp.swift           # 入口
│   ├── ContentView.swift              # 主页（纯地图）+ 悬浮定位/历史按钮
│   ├── Models/WorkoutSummary.swift    # 运动模型 + 距离/配速
│   ├── Managers/
│   │   ├── HealthKitManager.swift     # 权限 + 读取运动/轨迹
│   │   ├── LocationTracker.swift      # 实时定位（CoreLocation）
│   │   ├── WorkoutSaver.swift         # 保存回 HealthKit
│   │   └── GPXExporter.swift          # 轨迹导出 GPX
│   └── Views/
│       ├── RecordView.swift           # 主页地图容器 + 历史覆盖层
│       ├── HistoryView.swift          # 历史列表
│       ├── WorkoutDetailView.swift    # 详情 + 轨迹地图 + GPX 导出
│       └── RouteMapView.swift         # MKMapView 轨迹 + 自绘定位蓝点 + GCJ-02 转换
├── watchOS/MotionTrackWatch/          # Watch App（target: MotionTrackWatch）
│   ├── MotionTrackWatchApp.swift
│   ├── WatchWorkoutManager.swift      # HKWorkoutSession + 轨迹写入
│   └── WatchRootView.swift
├── AppIcon/                           # 图标源图（粉紫渐变拱形，浅/深 + watch）
├── ci/                                # CI 工程生成配置
├── project.yml                        # XcodeGen 声明（CI 自动生成 .xcodeproj）
├── iosforge.toml.example              # 第三方云打包配置示例
└── MotionTrack界面预览.html            # 界面预览
```

## 三、Xcode 搭建（约 30 分钟）

1. 新建 iOS App 项目 `MotionTrack`（SwiftUI / Swift）；再加 watchOS Watch App target `MotionTrackWatch`（不勾 Notification Scene）。
2. 删除模板生成的 `MotionTrackApp.swift` / `ContentView.swift`，把本仓库 `iOS/MotionTrack/`、`watchOS/MotionTrackWatch/` 按原目录拖入（分别勾对应 target）。
3. 两个 target 加 `HealthKit` capability；iPhone target 加 `Background Modes` 勾 `Location updates`。
4. Info.plist 加权限文案（写实，审核会看）：`NSLocationWhenInUseUsageDescription`、`NSLocationAlwaysAndWhenInUseUsageDescription`、`NSHealthShareUsageDescription`、`NSHealthUpdateUsageDescription`；Watch target 也要 `NSLocationWhenInUseUsageDescription`。
5. 先跑 `MotionTrackWatch` 到手表（权限全允许），再跑 `MotionTrack` 到手机，历史页刷新即可看到手表记录。

## 四、数据流

- **手表记录（推荐）**：`HKWorkoutSession` 管状态，`CLLocationManager` 收 GPS，`HKWorkoutRouteBuilder` 写轨迹；`finishWorkout` 后才能 `finishRoute(with: workout)`（顺序不能反）。
- **iPhone 展示**：`HKSampleQuery` 查 `HKWorkout` → `HKWorkoutRouteQuery` 取 `[CLLocation]` → `MKMapView` 画折线。
- **iPhone 独立记录**：`LocationTracker` 采点 → `WorkoutSaver` 写回 HealthKit，历史页统一展示。
- 数据同时出现在系统「健康」「体能训练」App，不重复造轮子。心率只有手表能采。

## 五、排坑清单

- **坐标系**：GPS 是 WGS-84，国内底图是 GCJ-02，`RouteMapView` 渲染前统一转换（境外原样），否则整体偏移几十到几百米。存储/GPX 保持 WGS-84。
- **蓝点**：用自绘 `CurrentLocationAnnotation` + 8 米位移防抖（系统 `showsUserLocation` 无法设 distanceFilter，静止时 GPS 噪声会让蓝点乱飘）。
- **后台定位**：Info.plist 的 `UIBackgroundModes = location` + 用户授权「始终」。
- **地图渲染时序**：`setRegion` 与 `addOverlay` 必须在稳定时序内完成，首次 fit 用 `animated: false` 一步定格，否则打开时轨迹空白、滑一下才出现。
- **iOS 15 兼容**：部署目标锁 15.0，代码里不用 16+/17+ API（`NavigationStack`/`ShareLink`/`Grid` 等均已替代）。
- **模拟器测不了轨迹**，必须真机；HealthKit 权限用途文案必须写实。

## 六、构建

**GitHub Actions（无需 Mac）**：仓库自带 `project.yml`，CI 上 `xcodegen generate` 出 `.xcodeproj` → `xcodebuild archive`（unsigned）→ IPA。push 到 main 或 Actions 页手动触发，Artifact 下载 `MotionTrack-unsigned-ipa`。默认只构建 iPhone target（watchOS 在 `project.yml` 里注释着）。私有库每月 2000 分钟 macOS 额度（按 10 倍消耗 ≈ 200 分钟），public 免费。

**第三方云打包（iOSForge 等）**：需仓库内有 `.xcodeproj` 的服务，用 `iosforge.toml.example` 配置；工程由 CI 生成，不入库。

## 七、当前实现要点

- **主页**：全屏地图 + 悬浮「定位/历史」按钮（iOS 26+ 液态玻璃已弃用，改纯 SwiftUI 自实现悬浮栏）；点击定位回中当前位置。
- **轨迹**：主页叠加全部历史轨迹（低饱和 6 色循环，按时间取色），首开逐帧收拢 + 渐显；详情页单条轨迹 fit 视野，`.id(workout.id)` 隔离避免换记录时地图/数据复用。
- **图标**：粉 `#EC4899` → 紫 `#9333EA` 135° 渐变拱形，浅/深两套。
- **兼容**：iOS 15 部署目标；HealthKit API 用 Xcode 16.4+ 新签名。

## 八、后续可扩展

- `WCSession` 手表实时数据镜像到手机
- 公里分段 + 语音播报
- 轨迹抽稀/纠偏（Douglas-Peucker）
- Swift Charts 周/月统计
- GPX 加深/Keep/Strava 分享
- 锁屏 Widget、表盘 Complications
