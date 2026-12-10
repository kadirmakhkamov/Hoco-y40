import ActivityKit
import SwiftUI
import WidgetKit

@main
struct SoatimWidgetBundle: WidgetBundle {
    var body: some Widget {
        WatchLiveActivity()
    }
}

/// iPhone'dagi haqiqiy Dynamic Island va qulflangan ekran ko'rinishi.
struct WatchLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WatchActivityAttributes.self) { context in
            LockScreenView(name: context.attributes.deviceName, state: context.state)
                .padding(16)
                .activityBackgroundTint(Color.black.opacity(0.55))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let s = context.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label {
                        Text(batteryText(s))
                    } icon: {
                        Image(systemName: batteryIcon(s))
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(batteryColor(s))
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Label {
                        Text(s.heartRate > 0 ? "\(s.heartRate)" : "—")
                    } icon: {
                        Image(systemName: "heart.fill")
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.red)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(context.attributes.deviceName)
                        .font(.caption.bold())
                        .lineLimit(1)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 6) {
                        HStack {
                            Image(systemName: modeIcon(s))
                                .foregroundStyle(modeColor(s))
                            Text(s.detail).lineLimit(1)
                            Spacer()
                            Text("\(s.steps) qadam").monospacedDigit()
                        }
                        .font(.caption)
                        ProgressView(value: stepProgress(s))
                            .tint(.orange)
                    }
                }
            } compactLeading: {
                Image(systemName: modeIcon(s))
                    .foregroundStyle(modeColor(s))
            } compactTrailing: {
                Text(compactText(s))
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(modeColor(s))
            } minimal: {
                Image(systemName: modeIcon(s))
                    .foregroundStyle(modeColor(s))
            }
            .keylineTint(modeColor(s))
        }
    }
}

struct LockScreenView: View {
    let name: String
    let state: WatchActivityAttributes.ContentState

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().stroke(Color.orange.opacity(0.25), lineWidth: 6)
                Circle()
                    .trim(from: 0, to: stepProgress(state))
                    .stroke(Color.orange, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Image(systemName: "figure.walk")
                    .foregroundStyle(.orange)
            }
            .frame(width: 50, height: 50)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(name).font(.headline)
                    Circle()
                        .fill(state.connected ? Color.green : Color.orange)
                        .frame(width: 7, height: 7)
                }
                Label(state.detail, systemImage: modeIcon(state))
                    .font(.caption)
                    .foregroundStyle(modeColor(state))
                Text("\(state.steps) / \(state.stepGoal) qadam")
                    .font(.subheadline.monospacedDigit())
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 6) {
                Label(batteryText(state), systemImage: batteryIcon(state))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(batteryColor(state))
                if state.heartRate > 0 {
                    Label("\(state.heartRate)", systemImage: "heart.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.red)
                }
            }
        }
        .foregroundStyle(.white)
    }
}

// MARK: - Yordamchilar

private func stepProgress(_ s: WatchActivityAttributes.ContentState) -> Double {
    min(1, Double(s.steps) / Double(max(1, s.stepGoal)))
}

private func batteryText(_ s: WatchActivityAttributes.ContentState) -> String {
    s.battery >= 0 ? "\(s.battery)%" : "—"
}

private func batteryIcon(_ s: WatchActivityAttributes.ContentState) -> String {
    if s.charging { return "battery.100.bolt" }
    switch s.battery {
    case ..<0: return "battery.0"
    case 0..<15: return "battery.0"
    case 15..<40: return "battery.25"
    case 40..<65: return "battery.50"
    case 65..<90: return "battery.75"
    default: return "battery.100"
    }
}

private func batteryColor(_ s: WatchActivityAttributes.ContentState) -> Color {
    if s.charging { return .green }
    return (s.battery >= 0 && s.battery <= 20) ? .red : .green
}

private func modeIcon(_ s: WatchActivityAttributes.ContentState) -> String {
    switch s.mode {
    case "find": return "iphone.radiowaves.left.and.right"
    case "findWatch": return "bell.and.waves.left.and.right"
    case "sync": return "arrow.triangle.2.circlepath"
    case "measure": return "heart.fill"
    case "offline": return "applewatch.slash"
    default: return "applewatch"
    }
}

private func modeColor(_ s: WatchActivityAttributes.ContentState) -> Color {
    switch s.mode {
    case "find", "findWatch": return .yellow
    case "sync": return .cyan
    case "measure": return .red
    case "offline": return .gray
    default: return Color(red: 0.2, green: 0.85, blue: 0.7)
    }
}

private func compactText(_ s: WatchActivityAttributes.ContentState) -> String {
    switch s.mode {
    case "measure": return s.heartRate > 0 ? "\(s.heartRate)" : "…"
    case "sync": return "↻"
    case "find", "findWatch": return "!"
    default: return batteryText(s)
    }
}
