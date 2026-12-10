import ActivityKit
import Foundation
import UIKit

/// iPhone'dagi haqiqiy Dynamic Island (Live Activity) ni boshqaradi.
@MainActor
final class LiveActivityManager: ObservableObject {
    static let shared = LiveActivityManager()

    private var activity: Activity<WatchActivityAttributes>?
    private var lastState: WatchActivityAttributes.ContentState?
    private var lastFailure: Date?

    private init() {}

    /// Foydalanuvchi sozlamasi (standart: yoqilgan).
    var enabled: Bool {
        UserDefaults.standard.object(forKey: "dynamicIsland") as? Bool ?? true
    }

    func setEnabled(_ on: Bool) {
        UserDefaults.standard.set(on, forKey: "dynamicIsland")
        objectWillChange.send()
        if on {
            WatchStore.shared.refreshLiveActivity()
            if !ActivityAuthorizationInfo().areActivitiesEnabled {
                WatchStore.shared.show("iPhone Sozlamalar → Soatim → «Live Activities»ni yoqing")
            }
        } else {
            endAll()
        }
    }

    func show(name: String, state: WatchActivityAttributes.ContentState) {
        guard enabled, ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        if activity == nil {
            activity = Activity<WatchActivityAttributes>.activities.first
        }
        if activity == nil {
            // Yangi Live Activity faqat ilova ochiq turganda boshlanishi mumkin (iOS cheklovi).
            guard UIApplication.shared.applicationState == .active else { return }
            if let failed = lastFailure, Date().timeIntervalSince(failed) < 60 { return }
            do {
                activity = try Activity.request(
                    attributes: WatchActivityAttributes(deviceName: name),
                    content: ActivityContent(state: state, staleDate: nil),
                    pushType: nil)
                lastState = state
                lastFailure = nil
            } catch {
                lastFailure = Date()
                WatchStore.shared.log("Dynamic Island boshlanmadi: \(error.localizedDescription)", isError: true)
            }
            return
        }
        update(state)
    }

    /// Soat ajratilganda Live Activity'ni yopadi.
    func endIfNeeded() {
        if activity != nil || !Activity<WatchActivityAttributes>.activities.isEmpty {
            endAll()
        }
    }

    private func update(_ state: WatchActivityAttributes.ContentState) {
        guard let current = activity, state != lastState else { return }
        lastState = state
        let content = ActivityContent(state: state, staleDate: nil)
        Task {
            await current.update(content)
        }
    }

    func endAll() {
        let all = Activity<WatchActivityAttributes>.activities
        activity = nil
        lastState = nil
        Task {
            for item in all {
                await item.end(nil, dismissalPolicy: .immediate)
            }
        }
    }
}
