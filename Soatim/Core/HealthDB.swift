import Foundation

/// Soatdan olingan bitta o'lchov.
struct HealthSample: Codable, Hashable {
    /// steps, distance, calories, hr, spo2, bp, breath, temp, stress, hrv, sleep, sleepScore, workout
    let kind: String
    let time: Date
    let value: Double
    var value2: Double?
    var extra: [String: Double]?

    var key: String { "\(kind)|\(Int(time.timeIntervalSince1970))" }
}

struct DayValue: Identifiable, Hashable {
    let day: Date
    let value: Double
    var id: Date { day }
}

struct SleepNight: Identifiable, Hashable {
    let day: Date
    var deep: Double = 0
    var light: Double = 0
    var rem: Double = 0
    var awake: Double = 0
    var id: Date { day }
    var totalAsleep: Double { deep + light + rem }
}

/// Mahalliy sog'liq ma'lumotlari ombori (Documents/health.json).
@MainActor
final class HealthDB: ObservableObject {
    @Published private(set) var samples: [HealthSample] = []
    @Published private(set) var lastSync: Date?

    private var keys = Set<String>()
    private let fileURL: URL
    private let calendar = Calendar.current

    init() {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        fileURL = dir.appendingPathComponent("health.json")
        load()
        if let t = UserDefaults.standard.object(forKey: "lastSync") as? Date {
            lastSync = t
        }
    }

    private struct Stored: Codable {
        var samples: [HealthSample]
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let stored = try? JSONDecoder().decode(Stored.self, from: data) else { return }
        samples = stored.samples.sorted { $0.time < $1.time }
        keys = Set(samples.map(\.key))
    }

    private func save() {
        let snapshot = Stored(samples: samples)
        let url = fileURL
        DispatchQueue.global(qos: .utility).async {
            if let data = try? JSONEncoder().encode(snapshot) {
                try? data.write(to: url, options: .atomic)
            }
        }
    }

    /// Yangi namunalarni qo'shadi (takrorlanganlarini tashlab). Qo'shilganlar sonini qaytaradi.
    @discardableResult
    func merge(_ incoming: [HealthSample]) -> Int {
        var added = 0
        for s in incoming where !keys.contains(s.key) {
            keys.insert(s.key)
            samples.append(s)
            added += 1
        }
        if added > 0 {
            samples.sort { $0.time < $1.time }
            save()
        }
        lastSync = Date()
        UserDefaults.standard.set(lastSync, forKey: "lastSync")
        return added
    }

    func clearAll() {
        samples = []
        keys = []
        save()
    }

    // MARK: - So'rovlar

    func entries(_ kind: String, since: Date) -> [HealthSample] {
        samples.filter { $0.kind == kind && $0.time >= since }
    }

    func latest(_ kind: String) -> HealthSample? {
        samples.last { $0.kind == kind }
    }

    private func dayRange(_ days: Int) -> [Date] {
        let today = calendar.startOfDay(for: Date())
        return (0..<days).reversed().compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }
    }

    /// Kunlik yig'indi (qadamlar, kaloriya, masofa uchun).
    func dailySum(_ kind: String, days: Int) -> [DayValue] {
        let start = dayRange(days).first ?? Date()
        var totals: [Date: Double] = [:]
        for s in samples where s.kind == kind && s.time >= start {
            totals[calendar.startOfDay(for: s.time), default: 0] += s.value
        }
        return dayRange(days).map { DayValue(day: $0, value: totals[$0] ?? 0) }
    }

    /// Kunlik o'rtacha (puls, SpO2, stress uchun). Ma'lumot bo'lmagan kunlar tashlab ketiladi.
    func dailyAverage(_ kind: String, days: Int) -> [DayValue] {
        let start = dayRange(days).first ?? Date()
        var sum: [Date: Double] = [:]
        var count: [Date: Int] = [:]
        for s in samples where s.kind == kind && s.time >= start {
            let d = calendar.startOfDay(for: s.time)
            sum[d, default: 0] += s.value
            count[d, default: 0] += 1
        }
        return dayRange(days).compactMap { d in
            guard let c = count[d], c > 0 else { return nil }
            return DayValue(day: d, value: (sum[d] ?? 0) / Double(c))
        }
    }

    /// Uyqu tunlari: bo'lak uyg'onilgan kunga biriktiriladi (+6 soat siljitish).
    func sleepNights(days: Int) -> [SleepNight] {
        let start = dayRange(days).first.flatMap { calendar.date(byAdding: .hour, value: -12, to: $0) } ?? Date()
        var nights: [Date: SleepNight] = [:]
        for s in samples where s.kind == "sleep" && s.time >= start {
            let day = calendar.startOfDay(for: s.time.addingTimeInterval(6 * 3600))
            var night = nights[day] ?? SleepNight(day: day)
            let minutes = (s.value2 ?? 300) / 60
            switch Int(s.value) {
            case 1: night.deep += minutes
            case 2: night.light += minutes
            case 3: night.awake += minutes
            case 4: night.rem += minutes
            default: break
            }
            nights[day] = night
        }
        return nights.values.sorted { $0.day < $1.day }.suffix(days).map { $0 }
    }

    /// Bitta kundagi namunalar (grafik uchun).
    func entries(_ kind: String, on day: Date) -> [HealthSample] {
        let start = calendar.startOfDay(for: day)
        let end = calendar.date(byAdding: .day, value: 1, to: start) ?? start
        return samples.filter { $0.kind == kind && $0.time >= start && $0.time < end }
    }

    var workouts: [HealthSample] {
        samples.filter { $0.kind == "workout" }.sorted { $0.time > $1.time }
    }

    /// CSV eksport (ilovadan ulashish uchun).
    func csvExport() -> String {
        let f = ISO8601DateFormatter()
        var lines = ["turi,vaqt,qiymat,qiymat2"]
        for s in samples {
            lines.append("\(s.kind),\(f.string(from: s.time)),\(s.value),\(s.value2.map { String($0) } ?? "")")
        }
        return lines.joined(separator: "\n")
    }
}
