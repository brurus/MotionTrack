import Foundation
import HealthKit
import CoreLocation

/// 手表端独立记录：HKWorkoutSession 管运动状态，HKWorkoutRouteBuilder 管 GPS 轨迹
final class WatchWorkoutManager: NSObject, ObservableObject {
    @Published var isRunning = false
    @Published var distance: Double = 0        // 米
    @Published var heartRate: Double = 0       // 次/分
    @Published var elapsed: TimeInterval = 0   // 秒
    @Published var routePoints = 0
    @Published var message: String?

    private let store = HKHealthStore()
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?
    private var routeBuilder: HKWorkoutRouteBuilder?
    private let locationManager = CLLocationManager()
    private var statsTimer: Timer?

    // MARK: - 权限

    func requestAuthorization() {
        guard HKHealthStore.isHealthDataAvailable() else {
            message = "此设备不支持 HealthKit"
            return
        }
        guard let heartRate = HKObjectType.quantityType(forIdentifier: .heartRate) else { return }
        let share: Set<HKSampleType> = [HKObjectType.workoutType(), HKSeriesType.workoutRoute()]
        let read: Set<HKObjectType> = [heartRate]
        store.requestAuthorization(toShare: share, read: read) { [weak self] _, _ in
            DispatchQueue.main.async {
                // 手表端 WhenInUse 即可：会话在跑时系统放行后台定位
                self?.locationManager.requestWhenInUseAuthorization()
            }
        }
    }

    // MARK: - 开始 / 结束

    func start(activityType: HKWorkoutActivityType) {
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = activityType
        // 注：locationType（watchOS 10+ API）已移除，保证 deployment target 9.0 可编译（与 iPhone 侧 v4 修复一致）

        do {
            let session = try HKWorkoutSession(healthStore: store, configuration: configuration)
            let builder = session.associatedWorkoutBuilder()
            builder.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: configuration)
            let routeBuilder = HKWorkoutRouteBuilder(healthStore: store, device: .local())

            session.delegate = self
            self.session = session
            self.builder = builder
            self.routeBuilder = routeBuilder

            locationManager.delegate = self
            locationManager.desiredAccuracy = kCLLocationAccuracyBest
            locationManager.activityType = .fitness
            locationManager.allowsBackgroundLocationUpdates = true

            distance = 0
            heartRate = 0
            elapsed = 0
            routePoints = 0

            try session.startActivity(with: Date())
            builder.beginCollection(at: Date()) { _, _ in }
            locationManager.startUpdatingLocation()
            startStatsTimer()

            isRunning = true
        } catch {
            message = "启动失败: \(error.localizedDescription)"
        }
    }

    func stop() {
        guard let session = session else { return }
        locationManager.stopUpdatingLocation()
        session.end()
    }

    private func teardown() {
        statsTimer?.invalidate()
        statsTimer = nil
        isRunning = false
    }

    // MARK: - 实时数据（每秒刷新）

    private func startStatsTimer() {
        statsTimer?.invalidate()
        statsTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.refreshStats()
        }
    }

    private func refreshStats() {
        guard let builder = builder else { return }
        elapsed = builder.elapsedTime
        if let stats = builder.statistics(for: HKQuantityType(.distanceWalkingRunning)) {
            distance = stats.sumQuantity?.doubleValue(for: .meter()) ?? distance
        }
        if let stats = builder.statistics(for: HKQuantityType(.heartRate)),
           let latest = stats.mostRecentQuantity() {
            heartRate = latest.doubleValue(for: HKUnit.count().unitDivided(by: HKUnit.minute()))
        }
    }

    // MARK: - 保存到 HealthKit（顺序：endCollection -> finishWorkout -> finishRoute）

    private func saveWorkout() {
        guard let builder = builder, let routeBuilder = routeBuilder else { return }
        builder.endCollection(at: Date()) { _, _ in
            builder.finishWorkout { [weak self] workout, error in
                guard let workout = workout else {
                    DispatchQueue.main.async {
                        self?.teardown()
                        self?.message = error?.localizedDescription ?? "保存失败"
                    }
                    return
                }
                routeBuilder.finishRoute(with: workout, metadata: nil) { _, routeError in
                    DispatchQueue.main.async {
                        self?.teardown()
                        if let routeError = routeError {
                            self?.message = "运动已保存，路线失败: \(routeError.localizedDescription)"
                        } else {
                            self?.message = "已保存到健康 App"
                        }
                    }
                }
            }
        }
    }
}

// MARK: - HKWorkoutSessionDelegate

extension WatchWorkoutManager: HKWorkoutSessionDelegate {
    func workoutSession(_ workoutSession: HKWorkoutSession,
                        didChangeTo toState: HKWorkoutSessionState,
                        from fromState: HKWorkoutSessionState,
                        date: Date) {
        DispatchQueue.main.async {
            switch toState {
            case .running:
                self.isRunning = true
            case .ended:
                self.saveWorkout()
            case .stopped, .paused, .prepared, .notStarted:
                break
            @unknown default:
                break
            }
        }
    }

    func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
        DispatchQueue.main.async {
            self.teardown()
            self.message = error.localizedDescription
        }
    }
}

// MARK: - CLLocationManagerDelegate

extension WatchWorkoutManager: CLLocationManagerDelegate {
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard isRunning else { return }
        // 过滤漂移点
        let valid = locations.filter { $0.horizontalAccuracy >= 0 && $0.horizontalAccuracy <= 25 }
        guard !valid.isEmpty else { return }
        routeBuilder?.insertRouteData(valid) { _, error in
            if let error = error {
                print("轨迹点写入失败: \(error.localizedDescription)")
            }
        }
        DispatchQueue.main.async {
            self.routePoints += valid.count
        }
    }
}
