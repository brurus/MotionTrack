import SwiftUI
import UIKit   // v31 修正21：UIScreen 兜底取全屏高度（覆盖层卡片，同修正5/20 思路）

/// v31 修正56（Boss：圆角一律优先用系统同心 / 容器相对 API，禁止手算硬编码）：
/// 两页唯一的外容器半径真源。内层卡片半径一律由 ContainerRelativeShape 按
/// 「内半径 = 外半径 − 内边距」自动推导，源码里不写第二个半径字面量。
/// 36 的来源：内层卡片 20（Boss 定）+ 四周内缩 16（Boss 定）= 36。
/// 系统没有暴露「当前默认容器半径」常量，故这一处字面量落在 Boss 规则 2 的
/// 「除非系统 API 不可用」豁免内——内外关系全部交给 API 推导。
enum CornerMetrics {
    /// 外容器（详情 sheet / 历史卡）上圆角
    static let container: CGFloat = 36
    /// 卡片四周内缩，同时是同心推导用的偏移量
    static let inset: CGFloat = 16
}

/// v31 修正29：scrollDisabled 是 iOS 16+ API（GitHub Actions 强制部署目标 15.0，
/// 必须 #available 守卫否则 Actions 编译失败——修正13 同型教训）。
/// 收进兼容扩展：iOS 16+ 关滚动消回弹（系统 sheet 效果），iOS 15 回落原状。
extension View {
    @ViewBuilder func scrollDisabledIfAvailable(_ disabled: Bool) -> some View {
        if #available(iOS 16.0, *) {
            self.scrollDisabled(disabled)
        } else {
            self
        }
    }
}

/// v31 修正53（Boss：改用官方方案）：详情页改为系统 .sheet 呈现，需要 iOS 16+ 的
/// presentationDetents / presentationDragIndicator。部署目标锁 15.0，故收进兼容扩展
/// （同 scrollDisabledIfAvailable 思路）。iOS 15 回落为整屏 sheet，行为依旧正确。
/// v31c54（Boss：详情页上面两个圆角不对 + 两页圆角统一）：改系统 .sheet 后圆角由 UIKit
/// 提供，默认是系统值（≈10pt），不等于我们要的同心外径 → 显式补 presentationCornerRadius。
/// 它是 iOS 16.4+ API（16.0 只有 detents / dragIndicator），故分两层守卫：
/// 16.4+ 带圆角，16.0~16.3 回落系统默认。
/// v31c56：半径改读 CornerMetrics.container（36）——与内层卡片 20 保持同心。
extension View {
    @ViewBuilder func detailSheetPresentation() -> some View {
        if #available(iOS 16.4, *) {
            self.presentationDetents([.fraction(0.75)])
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(CornerMetrics.container)
        } else if #available(iOS 16.0, *) {
            self.presentationDetents([.fraction(0.75)])
                .presentationDragIndicator(.visible)
        } else {
            self
        }
    }
}

struct ContentView: View {
    // v31c88（Boss：去掉 Tab 栏，只留历史入口，按钮移到屏幕侧边——右侧 · 圆形 · 偏下，
    // 「设计官方一点」）：原底部悬浮胶囊 Tab 栏（记录 / 历史 两项）整条移除——
    // 记录页是唯一底页、常驻地图无需切回，历史改为一枚官方范式圆形浮动按钮，
    // 浮于地图右下角（SF Symbol 图标 + 系统材质圆底 + 官方按压收敛，详见 HistoryFloatingButton）。
    // 布局要点（沿用 v31 多轮反馈的结论）：
    // - 按钮锚定在「安全区底边」上方（ZStack 布局区不含 Home Indicator 区域，
    //   .padding(.bottom, 72) = 安全区底边再上移 72pt，落在偏下拇指热区，不压 Home Indicator）；
    // - 地图本身由 RecordView 用 max(geo, 屏幕物理尺寸) 兜底铺满整屏（见 RecordView），
    //   因此按钮后方/下方都是地图，不会露出窗口底色留白；
    // - 主界面是纯地图（RecordView 内无其他控件），右下角按钮零遮挡。
    //
    // 弹层演进（Boss 多轮反馈）：
    // - 修正 11~14：历史页 = 系统 sheet（80% 屏高 + 抓手 + 下拉/暗区/✕ 关闭）；
    // - 修正 19：详情页 = 历史 sheet 内嵌系统 sheet（70%）——真机暴露两个问题：
    //   ① 系统 sheet 嵌套把外层历史页一起压到 70%（Boss：「历史页一起降低」）；
    //   ② 系统 sheet 下拉手势挂在整张 sheet，会捕获详情卡下拉把历史页一起拉走
    //      （Boss：「详情下拉时历史页也被关」）；
    // - 修正 20：详情改历史页内自定义覆盖层（解决①，②仍在——外层还是系统 sheet）；
    // - 修正 21：历史页也弃系统 sheet 改自定义覆盖层，与详情层同为 ZStack 兄弟层，
    //   各自挂各自的手势——「下拉只关最上层」语义完全可控；
    // - 修正 47~52：六轮修详情页自绘下拉关闭手势漏洞，全部写在 DragGesture.onChanged 里，
    //   真机因 iOS 手势竞争（子视图 ScrollView pan 优先）从未执行，Boss 仍反馈
    //   「滑到底停顿再回拉触发关闭 / 不能回拉」；
    // - 修正 53（本版，Boss：看看官方方案）：**详情页回归官方系统 .sheet**——
    //   由 UIKit 原生 handle「内容滚动 vs 下拉关闭」：内容未到顶时下拉只滚内容、
    //   到顶才下拉关闭，彻底根治手势竞争。详情层不再是 ZStack 兄弟覆盖层，
    //   改为 ContentView 的 .sheet(item:) 呈现；历史页保持自绘覆盖层不变（Boss 未反馈异常）。
    /// v31c88：原 `selected: Tab`（record / history 两态）简化为单一 Bool——
    /// 只剩历史一个入口，不再需要 tab 概念。
    @State private var showHistory = false
    /// v31c90：定位按钮触发信号。点击定位按钮 +1，RecordView → RouteMapView 收到后
    /// 把地图回当前定位位置（不旋转、不持续跟随方向）。
    @State private var recenterNonce = 0
    /// 详情页当前运动记录（历史页内点行置值），仅驱动 .sheet 的 item。
    @State private var detailWorkout: WorkoutSummary?
    /// 历史覆盖层下拉关闭的实时位移（同时驱动暗区淡出）
    @State private var historyDrag: CGFloat = 0
    /// 可取消的关闭任务（滑出动画跑完后再移除节点，时长见 sheetAnimationDuration）。
    /// 重开时 cancel 掉，避免动画没走完的窗口内「关一半又开」导致节点被旧任务误关 / 残留离屏位移
    @State private var historyCloseItem: DispatchWorkItem?
    /// 历史列表是否滚到顶（HistoryView 首行可见性回传）——未到顶时
    /// 下拉只滚列表、不关卡（Boss 2026-10-15：「向下滑动记录列表，整个页面也会触发关闭」）。
    /// 到顶下拉跟手时 historyDrag > 0 → scrollLocked 关掉列表滚动消回弹
    /// （iOS 16+ scrollDisabled，对齐系统 sheet 的零回弹效果）
    @State private var historyListAtTop = true
    /// 本段触摸期间历史列表是否**滚过**（内容离开过顶部）。由 HistoryView 的
    /// onPreferenceChange 每帧维护：minY < -1（内容离开顶部）置位、minY > 1
    /// （顶部橡皮筋出现 = 新下拉交互开始）清零。信号由滚动驱动、每帧必跑，
    /// 与 DragGesture 回调时序无关——取代修正47~52 的全部「段内浏览过」判定。
    @State private var historyScrolledThisDrag = false

    // v31 修正57（Boss：历史页展出动画改成和详情页一样，去掉回弹）：
    // 详情页是官方系统 .sheet，UIKit 的展出 / 回位 / 滑出**全程零过冲**——到终点即停，
    // 绝不越过终点再荡回来。历史层原来是三个欠阻尼弹簧（dampingFraction 0.83/0.80/0.82
    // 全部 < 1），数学上必然冲过终点：过冲幅度 = e^(−πζ/√(1−ζ²))，乘到卡片 640pt 的
    // 行程上就是展出 +6.0pt、滑出 +7.1pt、回位 +1.2pt——这正是真机上看到的「回弹」。
    // 改**临界阻尼**（dampingFraction = 1.0）：二阶系统「不过冲」的最快解，仍是弹簧 API、
    // 同样 0.4s 到位，观感与系统 sheet 对齐。
    //
    // 顺带把三段合成一条常量。它们原本各写一份是为了「按距离比补偿」（修正36：位移 =
    // 卡片自身高度，历史 80% / 详情 75% 观感不同）；详情改系统 sheet 后已无同参数对照，
    // 且零过冲下不存在「过冲位移」这回事，只剩抵达时间需要一致 → 一条曲线足够，
    // 也回归项目「动画参数收 private static let 单点控制」的规矩（修正36 立的）。
    // v31 修正59（Boss：历史页弹出比官方 sheet 慢）：修正57 的临界阻尼(z=1.0)是二阶系统最慢的
    // 不振荡解，到位约 423ms，比官方 sheet(轻微欠阻尼约 250ms)慢约 170ms。改为轻微欠阻尼
    // r=0.38 / z=0.85：过冲约 0.5%(640pt 行程约 3pt)几乎无感，到位约 260ms，弹性观感对齐官方。
    // 三段(展出/回位/滑出)继续共用此常量，回归「动画参数单点控制」规矩。
    private static let sheetAnimation = Animation.spring(response: 0.38, dampingFraction: 0.85)
    /// v31 修正59：曲线改 r=0.38/z=0.85 后到位约 0.26s，延时留 0.35s 余量，
    /// 否则动画未跑完节点就被移除 → 真机上卡片会瞬间消失（不是滑出去的）。
    private static let sheetAnimationDuration: Double = 0.35

    var body: some View {
        ZStack(alignment: .bottom) {
            RecordView(recenterNonce: $recenterNonce)
                .ignoresSafeArea(.all, edges: .bottom)

            // 右侧浮动按钮组（v31c88/c90：右侧 · 圆形 · 偏下拇指区）。
            // 上 = 定位（回当前位置），下 = 历史。贴右边缘用 maxWidth 撑满 + trailing 对齐，
            // ZStack 对齐保持 .bottom 不变——若改 .bottomTrailing，下方历史覆盖层卡片会被挤到右侧。
            VStack(alignment: .trailing, spacing: 14) {
                LocateFloatingButton { recenterNonce += 1 }
                HistoryFloatingButton { openHistory() }
            }
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, HistoryFloatingButton.margin)
                .padding(.bottom, HistoryFloatingButton.marginBottom)

            // 历史覆盖层（80% 全屏高 + 抓手 + 下拉/暗区关闭）——
            // 仍为自绘覆盖层（Boss 未反馈异常，详见 historyCard）。
            if showHistory {
                Color.black
                    .opacity(0.35 * (1 - min(Double(historyDrag) / 300, 1)))
                    .ignoresSafeArea()
                    .onTapGesture { closeHistory() }
                    .transition(.opacity)

                historyCard
            }

            // v31 修正53：详情页不再在此以自绘覆盖层呈现（见上方注释演进）。
            // 详情改为下方 .sheet(item: $detailWorkout) 系统 sheet 呈现。
        }
        // 开屏预热记录列表（写进单例缓存），让第一次打开历史页时列表就已经在位。
        .onAppear { HealthKitManager.shared.prefetchWorkouts() }
        // v31 修正53（Boss：改用官方系统 sheet）：详情页 = 系统 .sheet 呈现，
        // 由 UIKit 原生 handle「内容滚动 vs 下拉关闭」——滚到顶才关、未到顶只滚内容，
        // 彻底根治六轮自绘手势「滑到底停顿再回拉触发关闭 / 不能回拉」竞争问题。
        // 历史页保持自绘覆盖层不变（Boss 未反馈异常）。
        .sheet(item: $detailWorkout) { workout in
            // v31c109（Boss：详情页地图有概率先显示别的记录的轨迹）：**按记录 id 给详情
            // 内容单独身份**。`.sheet(item:)` 只按「有没有 item」决定弹不弹，内容节点本身
            // 不随 item 换身份——SwiftUI 会复用上一次的视图节点（连带复用里面的 MKMapView
            // 与 @StateObject 数据加载器）。表现就是：打开 B 时先看到 A 的轨迹（旧 MKMapView
            // 上的旧折线还在，要等下一次 update 才被换掉），且详情指标（步数/心率）因
            // loader.didLoad 已置位永远停在 A 的数据。
            // 加 .id 后每条记录都是全新子树：新的 MKMapView + 新的 DetailDataLoader，无残留。
            WorkoutDetailView(workout: workout)
                .id(workout.id)
                .detailSheetPresentation()
        }
    }

    /// 历史覆盖层卡片——80% 全屏高，bottom 对齐贴屏幕底；
    /// HistoryView 提供列表/刷新/✕（✕ 走 onClose 回调——系统 sheet 已弃，
    /// 环境 dismiss 不再适用）。
    private var historyCard: some View {
        VStack(spacing: 0) {
            // 顶部小抓手条：提示可下拉关闭（自定义卡片，无系统抓手）
            Capsule()
                .fill(Color(.separator))
                .frame(width: 36, height: 5)
                .padding(.top, 8)

            HistoryView(
                onClose: { closeHistory() },
                onSelect: { workout in
                    // v31 修正53：详情改为系统 .sheet 呈现——点行直接置 item 即弹出，
                    // 原生 sheet 自己 handle 手势与关闭，无需取消任务/归零位移/自定义动画
                    detailWorkout = workout
                },
                // 列表到顶状态回传（ContentView 门禁下拉关闭用）
                // 跟手关闭期间（historyDrag > 0）锁列表滚动消回弹
                // 本段滚过标记回传（onPreferenceChange 每帧维护）
                listAtTop: $historyListAtTop,
                scrollLocked: historyDrag > 0,
                scrolledThisDrag: $historyScrolledThisDrag
            )
        }
        .frame(height: UIScreen.main.bounds.height * 0.8)
        .background(Color(.systemGroupedBackground))
        // v31 修正56：外容器形状在此单点声明，HistoryView 白卡的圆角由
        // ContainerRelativeShape 按内缩 16 推出 36 − 16 = 20。
        .containerShape(RoundedRectangle(cornerRadius: CornerMetrics.container, style: .continuous))
        .clipShape(TopRoundedRectangle(radius: CornerMetrics.container))  // 仅上圆角
        // 只补底部一段的背景层（上 Spacer 透明 + 下 60pt 同色条）延伸到真底填 34pt 缝；
        // 方条只落在方形底角区，不影响上圆角。
        .background(
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                Color(.systemGroupedBackground)
                    .frame(height: 60)
            }
            .ignoresSafeArea(edges: .bottom)
        )
        .offset(y: historyDrag)
        // 详情可见期间禁用手势（历史自定义覆盖层仍在底部，详情系统 sheet 盖住它，
        // 但保险起见保留禁用）
        .disabled(detailWorkout != nil)
        // 改 .simultaneousGesture，历史内容区照常滚、向下拖跟手关闭。
        // 列表未到顶时下拉只滚列表（historyDrag 归零不跟手），到顶才跟手关闭。
        // 到顶跟手时 historyDrag > 0 经 scrollLocked 把列表滚动关掉（iOS 16+ scrollDisabled），
        // 消除橡皮筋回弹，与系统 sheet 一致。
        // 本段滚过标记（historyScrolledThisDrag）由 HistoryView 的 onPreferenceChange 每帧维护，
        // onChanged/onEnded 实时判定 listAtTop && !本段滚过——回拉途中 listAtTop 恒 false，
        // 卡片物理上不可能跟手，停多久、松不松手都一样（Boss：滑到底不管停多久都能回拉到顶）。
        .simultaneousGesture(
            DragGesture(minimumDistance: 8)
                .onChanged { value in
                    let allowed = historyListAtTop && !historyScrolledThisDrag
                    if allowed && value.translation.height > 0 {
                        historyDrag = value.translation.height
                    } else if !allowed {
                        historyDrag = 0
                    }
                }
                .onEnded { value in
                    let allowed = historyListAtTop && !historyScrolledThisDrag
                    historyScrolledThisDrag = false
                    if allowed && value.translation.height > 120 {
                        closeHistory()
                    } else {
                        // v31 修正57：松手回位与展出同曲线（临界阻尼，零过冲）。
                        withAnimation(ContentView.sheetAnimation) { historyDrag = 0 }
                    }
                }
        )
        .transition(.move(edge: .bottom))
    }

    /// v31c88：打开历史覆盖层。逻辑照搬原 FloatingTabBar 的 Binding setter 里
    /// `newValue == .history` 分支：取消可能存在的「滑出后移除」任务并归零位移，
    /// 防止上一轮关闭的定时器（延时 = sheetAnimationDuration）在重开后才触发、把刚开的页又关掉。
    private func openHistory() {
        historyCloseItem?.cancel()
        historyDrag = 0
        // v31 修正57：展出动画（历史卡 .move 过渡）与详情页系统 sheet 观感对齐。
        withAnimation(ContentView.sheetAnimation) {
            showHistory = true
        }
    }

    /// 改为「先确定性滑出、后移除节点」——把 historyDrag 弹簧动画到整屏高
    /// （卡片滑出底部、暗区随 opacity 公式淡出），动画跑完后（延时 = sheetAnimationDuration）
    /// 才置回 showHistory = false 并归零位移（任务可取消，重开不会误关）。
    private func closeHistory() {
        historyCloseItem?.cancel()
        // v31 修正57：滑出与展出同曲线（临界阻尼，零过冲——原来会甩过头再荡回来）。
        withAnimation(ContentView.sheetAnimation) {
            historyDrag = UIScreen.main.bounds.height
        }
        let item = DispatchWorkItem {
            showHistory = false
            historyDrag = 0
        }
        historyCloseItem = item
        // v31 修正57：延时必须读同一个时长常量（原来写死 0.35 是对着旧的 0.38 弹簧调的），
        // 否则曲线改 0.4 后动画还没走完节点就被摘掉，真机上看到卡片「啪」地消失。
        DispatchQueue.main.asyncAfter(deadline: .now() + ContentView.sheetAnimationDuration, execute: item)
    }
}

/// v31c88（Boss：去掉 Tab 栏只留历史入口；右侧 · 圆形 · 偏下；「设计官方一点」）：
/// 造型对齐苹果官方浮动按钮范式（地图 App 圆形浮动按钮同款语言）：
/// - 历史图标现为 FontAwesome `rectangle-list` 矢量（v31c95 起，与定位箭头同为 FA 家族、实心同色、视觉配套；
///   风格和原 SF Symbol `list.bullet.rectangle` 几乎一致）；
/// - 系统材质圆底 `.regularMaterial, in: Circle()`——官方磨砂、深浅色自动适配。
///   用 regular 而非原 Tab 栏的 thin：thin 在大胶囊上合适，48pt 小圆底会被地图背景冲淡；
/// - 图标 `.foregroundStyle(.primary)`——官方按钮不滥用强调色（强调色留给页面内交互）；
/// - 按压反馈走官方 ButtonStyle 路线：按下 scaleEffect 收敛 0.90、松手回弹，
///   easeOut 0.15s（.snappy 需 iOS 17，本项目部署目标 16.0 故不用）；
/// - 直径 48（HIG 最小触控 44 之上留余量），不描边（官方浮动按钮不描边，材质 + 阴影足够浮起）。
struct HistoryFloatingButton: View {
    /// 点击动作（ContentView.openHistory）
    var action: () -> Void

    /// 圆形按钮直径（HIG 最小触控 44 之上留余量）
    static let diameter: CGFloat = 48
    /// 右侧边距
    static let margin: CGFloat = 16
    /// 距「安全区底边」的距离——偏下拇指热区（Boss：左右手都能轻松按到）。
    /// ZStack 布局区不含 Home Indicator 区域，72pt 即安全区底边再上移 72pt。
    static let marginBottom: CGFloat = 72
    /// 图标实际边长——复用定位箭头（LocateFloatingButton.iconSize），两者同为 FA 矢量、
    /// 同款「墨迹归一化」几何、统一 targetInkHeight=20pt，墨迹等高即视觉等大（Boss：两图标一样大小）。
    static let iconSize: CGFloat = LocateFloatingButton.iconSize

    var body: some View {
        Button(action: action) {
            ListUnorderedShape()
                // v31c107（Boss：历史图标换成 ci:list-unordered 圆点+横条，颜色是否统一——是）：
                // 与定位箭头**完全同一条渲染路径**（Shape + .foregroundStyle(Color.primary)），
                // 两者在 .regularMaterial 上受**同样的材质通透（vibrancy）合成**——
                // 颜色天然统一，不再需要 Canvas 时代的 context.opacity 手动补偿（已移除）。
                .foregroundStyle(Color.primary)
                // 两层 frame：内层定图标尺寸（对齐定位箭头 iconSize，两图标视觉等大），
                // 外层撑到按钮直径——background 填充最外层 frame，圆底仍是整颗 48pt。
                .frame(width: Self.iconSize, height: Self.iconSize)
                .frame(width: Self.diameter, height: Self.diameter)
                // 材质圆底放进 label 内：按压收敛时圆底跟着一起缩（整颗按钮被按下）
                .background(.regularMaterial, in: Circle())
        }
        .buttonStyle(PressScaleButtonStyle())
        // 阴影放在 buttonStyle 外层：按压时圆底收敛、阴影保持，观感更稳
        .shadow(color: .black.opacity(0.18), radius: 8, y: 4)
        .accessibilityLabel("历史")
        .accessibilityHint("显示全部运动记录")
    }
}

/// v31c90（Boss：重新加定位按钮，简化版——只回当前位置、不旋转/不带方向标识；
/// 点击效果与历史按钮完全一致）：造型对齐苹果官方浮动按钮范式，与 HistoryFloatingButton
/// 共用圆形材质底 + 按压收敛 + 阴影，仅内部图标换成自绘向上箭头（C 候选）。
struct LocateFloatingButton: View {
    /// 点击动作（ContentView 把 recenterNonce +1 → RouteMapView 收到后回当前位置）
    var action: () -> Void

    /// 圆形按钮直径（与历史按钮同款，HIG 最小触控 44 之上留余量）
    static let diameter: CGFloat = HistoryFloatingButton.diameter

    /// 图标实际边长（内层 frame）。历史按钮的 iconSize 直接复用本值（= LocateFloatingButton.iconSize），
    /// 两按钮图标都用「墨迹归一化」几何，以 targetInkHeight=20pt 为统一基准，天然等高、视觉等大。
    /// 取 34：给宽图标（矩形列表，墨迹宽高比 1.286）留出横向边距避免溢出；同时让墨迹（≈20pt）
    /// 占 48pt 按钮直径约 42%，不偏大也不偏小。
    static let iconSize: CGFloat = 34

    var body: some View {
        Button(action: action) {
            NavigateShape()
                // 与历史按钮完全同款着色 API：foregroundStyle(Color.primary) 显式压住
                // Button 默认 tint（accent 蓝），避免 fill(.primary) 被 tint 混合导致
                // 浅色偏蓝深色、深色偏蓝白，与历史图标颜色不一致。
                .foregroundStyle(Color.primary)
                // 两层 frame：内层定图标尺寸（墨迹 20pt，与历史图标等大），
                // 外层撑到按钮直径——background 填充的是最外层 frame，圆底仍是整颗 48pt。
                .frame(width: Self.iconSize, height: Self.iconSize)
                .frame(width: Self.diameter, height: Self.diameter)
                // 材质圆底放进 label 内：按压收敛时圆底跟着一起缩（整颗按钮被按下）
                .background(.regularMaterial, in: Circle())
        }
        .buttonStyle(PressScaleButtonStyle())
        // 阴影放在 buttonStyle 外层：按压时圆底收敛、阴影保持，观感更稳
        .shadow(color: .black.opacity(0.18), radius: 8, y: 4)
        .accessibilityLabel("回到我的位置")
        .accessibilityHint("将地图移动到当前定位位置")
    }
}

/// v31c102（Boss：按键整个重新做，定位图标换 famicons/Ionicons `navigate`——圆角导航箭头，
/// 比 FA location-arrow 墨块更厚更圆润，与线框历史图标的视觉重量更接近，消除「色差」观感）：
/// 尖朝右上、左翼横伸 + 下腿竖伸，全圆角转角。用官方 SVG path 归一化移植（圆弧精确展平为
/// 三次贝塞尔），在 viewBox(512×512) 内按墨迹包围盒 fit 到按钮 rect 中心，任意分辨率不糊。
/// 来源：Ionicons navigate (famicons/ionicons)，MIT License。
/// v31c101 视觉重心居中：箭头墨迹质量集中右上，包围盒中心 ≠ 视觉重心——
/// 精确数值积分重心 = (289.41, 222.63)（= 包围盒中心 (256,256) + (33.41, -33.37)）。
private struct NavigateShape: Shape {
    func path(in rect: CGRect) -> Path {
        // 与 RectangleListIcon 共用「墨迹归一化」几何：以真实墨迹包围盒为准缩放居中，
        // 统一「墨迹高度 = targetInkHeight」，两按钮图标自然等高、视觉等大。
        let margin = rect.width * 0.10
        let avail = rect.width - 2 * margin
        let targetInkHeight: CGFloat = 20
        // navigate 真实墨迹包围盒（viewBox 坐标）：x[48.0,464.0] y[48.0,464.0]（416×416 正方）
        let inkMinX: CGFloat = 48.0, inkMaxX: CGFloat = 464.0
        let inkMinY: CGFloat = 48.0, inkMaxY: CGFloat = 464.0
        let inkW = inkMaxX - inkMinX
        let inkH = inkMaxY - inkMinY
        // 视觉重心（对完整路径含圆弧做数值积分）——以重心对齐 rect 中心，视觉居中。
        let inkCx: CGFloat = 289.41
        let inkCy: CGFloat = 222.63
        // 统一以「墨迹高度」缩放，并对宽图标兜底（防止横向溢出）。
        let scale = min(targetInkHeight / inkH, avail / inkW)
        let tx = rect.midX - inkCx * scale
        let ty = rect.midY - inkCy * scale
        let f: (CGFloat, CGFloat) -> CGPoint = { x, y in
            CGPoint(x: x * scale + tx, y: y * scale + ty)
        }
        var p = Path()
        p.move(to: f(272.00, 464.00))
        p.addCurve(to: f(260.54, 459.17),
                   control1: f(267.68, 464.00), control2: f(263.55, 462.26))
        p.addCurve(to: f(256.00, 447.58),
                   control1: f(257.52, 456.07), control2: f(255.89, 451.90))
        p.addLine(to: f(256.00, 264.13))
        p.addCurve(to: f(248.00, 256.13),
                   control1: f(256.00, 259.71), control2: f(252.42, 256.13))
        p.addLine(to: f(64.41, 256.13))
        p.addCurve(to: f(48.92, 245.48),
                   control1: f(57.51, 256.21), control2: f(51.31, 251.95))
        p.addCurve(to: f(57.33, 225.61),
                   control1: f(46.16, 237.68), control2: f(49.81, 229.06))
        p.addLine(to: f(441.33, 49.46))
        p.addCurve(to: f(459.30, 52.68),
                   control1: f(447.41, 46.68), control2: f(454.57, 47.96))
        p.addCurve(to: f(462.55, 70.65),
                   control1: f(464.03, 57.41), control2: f(465.33, 64.57))
        p.addLine(to: f(286.55, 454.65))
        p.addCurve(to: f(272.00, 464.00),
                   control1: f(283.95, 460.35), control2: f(278.26, 464.00))
        p.closeSubpath()
        return p
    }
}

/// v31c107（Boss：历史图标换成 ci:list-unordered——纯「圆点 + 圆角横条」，无外框）：
/// **换它的核心目的是颜色统一**：本图标与定位箭头走**完全同一条渲染路径**
/// （`Shape + .foregroundStyle(Color.primary)`），两者在 `.regularMaterial` 上受同样的
/// 材质通透（vibrancy）合成——颜色天然一致，**不再需要 c105/c106 的 context.opacity
/// 手动补偿（已移除）**。
/// 几何按 Boss 提供的 ci--list-unordered.png（512×512）逐像素实测：
/// 圆点 (106, 149/256/362) r21.5；横条 x[171,426] 高 43、圆角 21.5（半高、两端半圆）；
/// 墨迹包围盒 x[85,426] y[128,383]（342×256，宽扁形）。
/// v31c103 规则沿用：与定位图标统一「contain-fit 进 20×20 墨迹方框」——宽边对齐 20pt，
/// 整体 20×15.0pt，与定位图标占位一样大；居中于墨迹包围盒中心（本图标对称）。
/// 纯正形填充无镂空，无 iOS 17 API。
private struct ListUnorderedShape: Shape {
    func path(in rect: CGRect) -> Path {
        // 与 NavigateShape 共用「墨迹归一化」几何：以真实墨迹包围盒为准缩放居中。
        let margin = rect.width * 0.10
        let avail = rect.width - 2 * margin
        let targetInk: CGFloat = 20
        // ci list-unordered 真实墨迹包围盒（按 Boss 的 PNG 实测，512×512 空间）
        let inkMinX: CGFloat = 85.0, inkMaxX: CGFloat = 426.0
        let inkMinY: CGFloat = 128.0, inkMaxY: CGFloat = 383.0
        let inkW = inkMaxX - inkMinX
        let inkH = inkMaxY - inkMinY
        let inkCx = (inkMinX + inkMaxX) / 2
        let inkCy = (inkMinY + inkMaxY) / 2
        // contain-fit 20×20：宽扁形以宽边对齐 20pt（与定位图标占位一致）
        let scale = min(targetInk / inkH, targetInk / inkW, avail / inkW)
        let tx = rect.midX - inkCx * scale
        let ty = rect.midY - inkCy * scale
        let f: (CGFloat, CGFloat) -> CGPoint = { x, y in
            CGPoint(x: x * scale + tx, y: y * scale + ty)
        }
        var p = Path()
        // 左侧三个实心圆点：(106,149/256/362) r21.5
        let r: CGFloat = 21.5
        for cy in [149.0, 256.0, 362.0] {
            let c = f(106.0, cy)
            p.addEllipse(in: CGRect(x: c.x - r * scale, y: c.y - r * scale,
                                    width: r * 2 * scale, height: r * 2 * scale))
        }
        // 右侧三条圆角横条：x[171,426] 高 43、圆角 21.5（= 半高，两端半圆），中心 y 同圆点
        for cy in [149.0, 256.0, 362.0] {
            let a = f(171.0, cy - r)
            let b = f(426.0, cy + r)
            p.addRoundedRect(in: CGRect(x: a.x, y: a.y,
                                        width: b.x - a.x, height: b.y - a.y),
                             cornerSize: CGSize(width: r * scale, height: r * scale))
        }
        return p
    }
}

/// 官方按压反馈：按下收敛到 0.90、松手回弹（iOS 16 兼容——.snappy 需 iOS 17）。
/// 走 ButtonStyle 官方路线而非自建 @State + 手势：isPressed 由系统维护，
/// 与键盘 / 辅助功能等系统交互路径行为一致。
private struct PressScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.90 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// 仅上圆角矩形（苹果官方 sheet 风格——底部上弹页只圆上方左右角，
/// 底部两角方形贴屏幕底边）。用自定义 Shape 而非 `UnevenRoundedRectangle`（iOS 16+），
/// 因 Actions 命令行强制 IPHONEOS_DEPLOYMENT_TARGET=15.0，必须 iOS 15 兼容。
struct TopRoundedRectangle: Shape {
    var radius: CGFloat
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let r = min(radius, rect.width / 2, rect.height / 2)
        p.move(to: CGPoint(x: rect.minX, y: rect.minY + r))
        // 左上角
        p.addQuadCurve(to: CGPoint(x: rect.minX + r, y: rect.minY),
                      control: CGPoint(x: rect.minX, y: rect.minY))
        // 上边到右上角
        p.addLine(to: CGPoint(x: rect.maxX - r, y: rect.minY))
        // 右上角
        p.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY + r),
                      control: CGPoint(x: rect.maxX, y: rect.minY))
        // 右侧到底边（方角）
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        // 底边（方角）
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

#Preview {
    ContentView()
}
