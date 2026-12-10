import Charts
import SwiftUI

/// Real vaqtda puls / SpO2 / qon bosimini o'lchash.
struct MeasureView: View {
    @EnvironmentObject var store: WatchStore
    @State private var measuring = false
    @State private var heartRate = true
    @State private var spo2 = false
    @State private var bloodPressure = false
    @State private var startedAt = Date()

    private var readings: [RealtimeReading] {
        store.realtime.filter { $0.time >= startedAt }
    }

    var body: some View {
        List {
            Section {
                Toggle("Puls", isOn: $heartRate)
                if FCBridge.hasHardwareFeature("spo2") {
                    Toggle("Qondagi kislorod (SpO2)", isOn: $spo2)
                }
                if FCBridge.hasHardwareFeature("bloodPressure") {
                    Toggle("Qon bosimi", isOn: $bloodPressure)
                }
            } header: {
                Text("Nimani o'lchaymiz")
            } footer: {
                Text("O'lchash vaqtida soatni bilagingizga mahkam taqing va qimirlamang. O'lchov 1–2 daqiqa davom etadi.")
            }
            .disabled(measuring)

            Section {
                if let last = readings.last {
                    HStack {
                        valueBlock("Puls", last.hr > 0 ? "\(last.hr)" : "—", "zarba/daq", .heart)
                        if spo2 { valueBlock("SpO2", last.spo2 > 0 ? "\(last.spo2)" : "—", "%", .oxygen) }
                        if bloodPressure {
                            valueBlock("Bosim", last.sys > 0 ? "\(last.sys)/\(last.dia)" : "—", "mmHg", .heart)
                        }
                    }
                    let hrPoints = readings.filter { $0.hr > 0 }
                    if hrPoints.count > 1 {
                        Chart(hrPoints) { r in
                            LineMark(x: .value("Vaqt", r.time), y: .value("Puls", r.hr))
                                .foregroundStyle(Color.heart)
                                .interpolationMethod(.catmullRom)
                        }
                        .chartYScale(domain: .automatic(includesZero: false))
                        .frame(height: 160)
                    }
                } else if measuring {
                    HStack {
                        ProgressView()
                        Text("Soatdan natija kutilmoqda…").foregroundStyle(.secondary)
                    }
                } else {
                    Text("«Boshlash»ni bosing").foregroundStyle(.secondary)
                }
            } header: {
                Text("Natija")
            }

            Section {
                Button {
                    measuring ? stop() : start()
                } label: {
                    Label(measuring ? "To'xtatish" : "Boshlash",
                          systemImage: measuring ? "stop.circle.fill" : "play.circle.fill")
                        .frame(maxWidth: .infinity)
                        .font(.headline)
                }
                .disabled(!store.isReady || (!heartRate && !spo2 && !bloodPressure))
            } footer: {
                Text("Bu ko'rsatkichlar tibbiy maqsadlar uchun emas, faqat umumiy sog'lomlik uchun.")
            }
        }
        .navigationTitle("O'lchash")
        .onDisappear {
            if measuring { stop() }
        }
    }

    private func valueBlock(_ title: String, _ value: String, _ unit: String, _ color: Color) -> some View {
        VStack(spacing: 2) {
            Text(title).font(.caption).foregroundStyle(color)
            Text(value).font(.title.bold()).monospacedDigit()
            Text(unit).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func start() {
        startedAt = Date()
        measuring = true
        FCBridge.startRealtime(heartRate: heartRate, spo2: spo2, bloodPressure: bloodPressure) { ok, error in
            if !ok {
                measuring = false
                store.show("O'lchashni boshlab bo'lmadi: \(error?.localizedDescription ?? "-")")
            }
        }
        let started = startedAt
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 130_000_000_000)
            if measuring && startedAt == started { stop() }
        }
    }

    private func stop() {
        measuring = false
        FCBridge.stopRealtime(completion: nil)
    }
}
