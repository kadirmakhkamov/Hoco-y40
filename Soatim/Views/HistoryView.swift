import Charts
import SwiftUI

struct HistoryView: View {
    @EnvironmentObject var db: HealthDB
    @EnvironmentObject var store: WatchStore

    enum Metric: String, CaseIterable, Identifiable {
        case steps = "Qadam"
        case heart = "Puls"
        case oxygen = "SpO2"
        case sleep = "Uyqu"
        case workout = "Sport"
        case other = "Boshqa"
        var id: String { rawValue }
    }

    @State private var metric: Metric = .steps
    @State private var days = 7

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    Picker("Ko'rsatkich", selection: $metric) {
                        ForEach(Metric.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    if metric != .workout {
                        Picker("Davr", selection: $days) {
                            Text("7 kun").tag(7)
                            Text("30 kun").tag(30)
                        }
                        .pickerStyle(.segmented)
                    }

                    switch metric {
                    case .steps: stepsSection
                    case .heart: heartSection
                    case .oxygen: oxygenSection
                    case .sleep: sleepSection
                    case .workout: workoutSection
                    case .other: otherSection
                    }

                    if db.samples.isEmpty {
                        Text("Hali ma'lumot yo'q. «Bugun» sahifasida «Sinxronlash»ni bosing.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .padding(.top, 8)
                    }
                }
                .padding()
            }
            .screenBackground()
            .navigationTitle("Tarix")
            .refreshable { await store.syncNow() }
        }
    }

    // MARK: - Qadamlar

    private var stepsSection: some View {
        let data = db.dailySum("steps", days: days)
        let total = data.reduce(0) { $0 + $1.value }
        let active = data.filter { $0.value > 0 }
        let avg = active.isEmpty ? 0 : total / Double(active.count)
        return VStack(alignment: .leading, spacing: 12) {
            summary([("O'rtacha", Fmt.number(avg)), ("Jami", Fmt.number(total)),
                     ("Eng ko'p", Fmt.number(data.map(\.value).max() ?? 0))])
            Chart(data) { d in
                BarMark(x: .value("Kun", d.day, unit: .day), y: .value("Qadam", d.value))
                    .foregroundStyle(Color.steps.gradient)
                    .cornerRadius(4)
            }
            .frame(height: 220)
            let dist = db.dailySum("distance", days: days).reduce(0) { $0 + $1.value }
            let kcal = db.dailySum("calories", days: days).reduce(0) { $0 + $1.value }
            if dist > 0 || kcal > 0 {
                summary([("Masofa", "\(Fmt.km(dist)) km"), ("Kaloriya", "\(Fmt.number(kcal)) kkal")])
            }
        }
        .card()
    }

    // MARK: - Puls

    private var heartSection: some View {
        let daily = db.dailyAverage("hr", days: days)
        let todaySamples = db.entries("hr", on: Date())
        let values = db.entries("hr", since: Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date()).map(\.value)
        return VStack(alignment: .leading, spacing: 12) {
            summary([("O'rtacha", values.isEmpty ? "—" : "\(Int(values.reduce(0, +) / Double(values.count)))"),
                     ("Eng past", values.min().map { "\(Int($0))" } ?? "—"),
                     ("Eng yuqori", values.max().map { "\(Int($0))" } ?? "—")])
            Text("Kunlik o'rtacha puls").font(.subheadline.weight(.medium))
            Chart(daily) { d in
                LineMark(x: .value("Kun", d.day, unit: .day), y: .value("Puls", d.value))
                    .foregroundStyle(Color.heart)
                    .interpolationMethod(.catmullRom)
                PointMark(x: .value("Kun", d.day, unit: .day), y: .value("Puls", d.value))
                    .foregroundStyle(Color.heart)
            }
            .chartYScale(domain: .automatic(includesZero: false))
            .frame(height: 180)
            if todaySamples.count > 1 {
                Text("Bugungi puls").font(.subheadline.weight(.medium))
                Chart(todaySamples, id: \.key) { s in
                    LineMark(x: .value("Vaqt", s.time), y: .value("Puls", s.value))
                        .foregroundStyle(Color.heart.opacity(0.8))
                }
                .chartYScale(domain: .automatic(includesZero: false))
                .frame(height: 160)
            }
        }
        .card()
    }

    // MARK: - SpO2

    private var oxygenSection: some View {
        let daily = db.dailyAverage("spo2", days: days)
        let values = daily.map(\.value)
        return VStack(alignment: .leading, spacing: 12) {
            summary([("O'rtacha", values.isEmpty ? "—" : String(format: "%.0f%%", values.reduce(0, +) / Double(values.count))),
                     ("Eng past", values.min().map { String(format: "%.0f%%", $0) } ?? "—")])
            Chart(daily) { d in
                PointMark(x: .value("Kun", d.day, unit: .day), y: .value("SpO2", d.value))
                    .foregroundStyle(Color.oxygen)
                    .symbolSize(70)
            }
            .chartYScale(domain: 85...100)
            .frame(height: 200)
            Text("Me'yor odatda 95–100%. Doimiy past ko'rsatkich bo'lsa shifokorga murojaat qiling.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .card()
    }

    // MARK: - Uyqu

    private struct SleepBar: Identifiable {
        let id = UUID()
        let day: Date
        let stage: String
        let minutes: Double
    }

    private var sleepSection: some View {
        let nights = db.sleepNights(days: days)
        var bars: [SleepBar] = []
        for n in nights {
            bars.append(SleepBar(day: n.day, stage: "Chuqur", minutes: n.deep))
            bars.append(SleepBar(day: n.day, stage: "Yengil", minutes: n.light))
            if n.rem > 0 { bars.append(SleepBar(day: n.day, stage: "REM", minutes: n.rem)) }
            if n.awake > 0 { bars.append(SleepBar(day: n.day, stage: "Uyg'oq", minutes: n.awake)) }
        }
        let asleep = nights.map(\.totalAsleep).filter { $0 > 0 }
        let avg = asleep.isEmpty ? 0 : asleep.reduce(0, +) / Double(asleep.count)
        return VStack(alignment: .leading, spacing: 12) {
            summary([("O'rtacha uyqu", avg > 0 ? Fmt.minutes(avg) : "—"),
                     ("Tunlar", "\(asleep.count)")])
            Chart(bars) { b in
                BarMark(x: .value("Kun", b.day, unit: .day), y: .value("Daqiqa", b.minutes / 60))
                    .foregroundStyle(by: .value("Bosqich", b.stage))
            }
            .chartForegroundStyleScale([
                "Chuqur": Color.sleepDeep, "Yengil": Color.sleepLight,
                "REM": Color.sleepRem, "Uyg'oq": Color.sleepAwake,
            ])
            .chartYAxisLabel("soat")
            .frame(height: 220)
            if let last = nights.last, last.totalAsleep > 0 {
                Text("Oxirgi tun: \(Fmt.minutes(last.totalAsleep)) (chuqur \(Fmt.minutes(last.deep)))")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .card()
    }

    // MARK: - Mashg'ulotlar

    private var workoutSection: some View {
        let list = db.workouts
        return VStack(alignment: .leading, spacing: 10) {
            if list.isEmpty {
                Text("Mashg'ulotlar hali yo'q. Soatda sport rejimini boshlang, tugagach ilova o'zi sinxronlaydi.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            ForEach(list, id: \.key) { w in
                let info = Names.workout(Int(w.value))
                HStack(spacing: 12) {
                    Image(systemName: info.1)
                        .font(.title2)
                        .foregroundStyle(Color.brand)
                        .frame(width: 40)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(info.0).font(.body.weight(.medium))
                        Text(Fmt.dateTime.string(from: w.time))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(workoutDetails(w))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                Divider()
            }
        }
        .card()
    }

    private func workoutDetails(_ w: HealthSample) -> String {
        var parts: [String] = []
        if let d = w.value2, d > 0 { parts.append(Fmt.minutes(d / 60)) }
        if let m = w.extra?["meters"], m > 0 { parts.append("\(Fmt.km(m)) km") }
        if let s = w.extra?["steps"], s > 0 { parts.append("\(Fmt.number(s)) qadam") }
        if let k = w.extra?["kcal"], k > 0 { parts.append("\(Fmt.number(k)) kkal") }
        if let h = w.extra?["avgHR"], h > 0 { parts.append("♥ \(Int(h))") }
        return parts.joined(separator: " · ")
    }

    // MARK: - Boshqa

    private var otherSection: some View {
        VStack(spacing: 14) {
            miniChart("Qon bosimi (sistolik)", kind: "bp", color: .heart, unit: "mmHg")
            miniChart("Stress indeksi", kind: "stress", color: .orange, unit: "")
            miniChart("Tana harorati", kind: "temp", color: .red, unit: "°C")
            miniChart("Nafas olish tezligi", kind: "breath", color: .teal, unit: "/daq")
            miniChart("HRV", kind: "hrv", color: .purple, unit: "ms")
        }
    }

    @ViewBuilder
    private func miniChart(_ title: String, kind: String, color: Color, unit: String) -> some View {
        let daily = db.dailyAverage(kind, days: days)
        if !daily.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(title).font(.headline)
                    Spacer()
                    if let last = daily.last {
                        Text(String(format: "%.0f %@", last.value, unit))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                Chart(daily) { d in
                    LineMark(x: .value("Kun", d.day, unit: .day), y: .value(title, d.value))
                        .foregroundStyle(color)
                    PointMark(x: .value("Kun", d.day, unit: .day), y: .value(title, d.value))
                        .foregroundStyle(color)
                }
                .chartYScale(domain: .automatic(includesZero: false))
                .frame(height: 140)
            }
            .card()
        }
    }

    // MARK: - Yordamchi

    private func summary(_ items: [(String, String)]) -> some View {
        HStack {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.0).font(.caption).foregroundStyle(.secondary)
                    Text(item.1).font(.headline).monospacedDigit()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}
