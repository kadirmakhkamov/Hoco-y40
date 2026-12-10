import ActivityKit
import Foundation

/// Dynamic Island / qulflangan ekrandagi «Live Activity» ma'lumotlari.
/// Bu fayl ham ilovada, ham widget kengaytmasida ishlatiladi.
struct WatchActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var connected: Bool
        var battery: Int          // -1 — noma'lum
        var charging: Bool
        var steps: Int
        var stepGoal: Int
        var heartRate: Int        // 0 — ma'lumot yo'q
        var mode: String          // idle, sync, measure, find, findWatch, offline
        var detail: String
    }

    var deviceName: String
}
