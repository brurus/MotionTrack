import SwiftUI
import Foundation

struct WatchRootView: View {
    @StateObject private var manager = WatchWorkoutManager()

    var body: some View {
        VStack(spacing: 10) {
            if manager.isRunning {
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(String(format: "%.2f", manager.distance / 1000))
                        .font(.system(size: 40, weight: .bold, design: .rounded).monospacedDigit())
                    Text("km")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 16) {
                    Label(formatTime(manager.elapsed), systemImage: "timer")
                    Label("\(Int(manager.heartRate))", systemImage: "heart.fill")
                        .foregroundStyle(.pink)
                }
                .font(.callout)

                Text("轨迹点 \(manager.routePoints)")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Button(role: .destructive) {
                    manager.stop()
                } label: {
                    Text("结束")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            } else {
                Text("选择运动")
                    .font(.headline)

                Button {
                    manager.start(activityType: .running)
                } label: {
                    Label("跑步", systemImage: "figure.run")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.green)

                Button {
                    manager.start(activityType: .walking)
                } label: {
                    Label("走路", systemImage: "figure.walk")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.blue)
            }

            if let message = manager.message {
                Text(message)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding()
        .onAppear { manager.requestAuthorization() }
    }

    private func formatTime(_ interval: TimeInterval) -> String {
        let total = Int(interval)
        return String(format: "%02d:%02d:%02d", total / 3600, (total % 3600) / 60, total % 60)
    }
}

#Preview {
    WatchRootView()
}
