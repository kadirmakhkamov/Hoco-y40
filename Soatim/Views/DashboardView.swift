import SwiftUI

struct DashboardView: View {
    @EnvironmentObject var store: WatchStore
    @EnvironmentObject var db: HealthDB
    @EnvironmentObject var weather: WeatherService
    @Binding var showConnect: Bool
    @AppStorage("goalSteps") private var goalSteps: Int = 8000

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    deviceCard
                    stepsCard
                    LazyVGrid(columns: columns, spacing: 12) {
                        StatTile(icon: "location.fill", color: .brand, title: "Masofa",
                                 value: Fmt.km(store.today["distanceMeters"] ?? 0), unit: "km")
                        StatTile(icon: "flame.fill", color: .steps, title: "Kaloriya",
                                 value: Fmt.number(store.today["kcal"] ?? 0), unit: "kkal")
                        StatTile(icon: "heart.fill", color: .heart, title: "Puls",
                                 value: heartRateText, unit: "zarba/daq")
                        StatTile(icon: "drop.fill", color: .oxygen, title: "SpO2",
                                 value: spo2Text, unit: "%")
                        if let bp = bloodPressureText {
                            StatTile(icon: "waveform.path.ecg", color: .heart, title: "Qon bosimi",
                                     value: bp, unit: "mmHg")
                        }
                        StatTile(icon: "timer", color: .brand, title: "Faol vaqt",
                                 value: "\(Int(store.today["activeMin"] ?? 0))", unit: "daq")
                    }
                    sleepCard
                    NavigationLink {
                        MeasureView()
                    } label: {
                        HStack {
                            Label("Hozir o'lchash (puls, SpO2)", systemImage: "waveform.path.ecg.rectangle")
                                .font(.headline)
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(.secondary)
                        }
                        .card()
                    }
                    .buttonStyle(.plain)
                    weatherCard
                }
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
            .screenBackground()
            .navigationTitle("Bugun")
            .refreshable {
                await store.syncNow()
            }
        }
    }

    // MARK: - Qurilma kartasi

    private var deviceCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: "applewatch")
                    .font(.system(size: 34))
                    .foregroundStyle(Color.brand)
                VStack(alignment: .leading, spacing: 3) {
                    Text(store.deviceName).font(.headline)
                    HStack(spacing: 6) {
                        Circle()
                            .fill(store.isReady ? Color.green : (store.phase == .noDevice ? Color.gray : Color.orange))
                            .frame(width: 8, height: 8)
                        Text(store.phase.title)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if let b = store.battery {
                    VStack(alignment: .trailing, spacing: 2) {
                        Image(systemName: batteryIcon(b))
                            .font(.title3)
                            .foregroundStyle(b <= 20 ? .red : .green)
                        Text("\(b)%").font(.caption.monospacedDigit())
                    }
                }
            }

            if store.syncing {
                ProgressView(value: store.syncProgress) {
                    Text("Sinxronlanmoqda… \(Int(store.syncProgress * 100))%")
                        .font(.caption)
                }
            } else {
                Text("Oxirgi sinxronlash: \(Fmt.relative(db.lastSync))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 10) {
                if store.isReady {
                    Button {
                        store.syncNow()
                    } label: {
                        Label("Sinxronlash", systemImage: "arrow.triangle.2.circlepath")
                            .frame(maxWidth: .infinity)
                    }
                    .primaryAction()
                    .disabled(store.syncing)

                    Button {
                        store.findingWatch ? store.stopFindWatch() : store.findWatch()
                    } label: {
                        Label(store.findingWatch ? "To'xtatish" : "Soatni topish",
                              systemImage: store.findingWatch ? "stop.fill" : "bell.and.waves.left.and.right")
                            .frame(maxWidth: .infinity)
                    }
                    .secondaryAction()
                } else if store.phase == .disconnected {
                    Button {
                        store.reconnect()
                    } label: {
                        Label("Qayta ulanish", systemImage: "arrow.clockwise")
                            .frame(maxWidth: .infinity)
                    }
                    .primaryAction()
                    Button {
                        showConnect = true
                    } label: {
                        Label("Boshqa soat", systemImage: "plus")
                            .frame(maxWidth: .infinity)
                    }
                    .secondaryAction()
                } else {
                    Button {
                        showConnect = true
                    } label: {
                        Label("Soatni ulash", systemImage: "link")
                            .frame(maxWidth: .infinity)
                    }
                    .primaryAction()
                }
            }
            .controlSize(.large)
        }
        .card()
    }

    private func batteryIcon(_ b: Int) -> String {
        if store.charging { return "battery.100.bolt" }
        switch b {
        case 0..<15: return "battery.0"
        case 15..<40: return "battery.25"
        case 40..<65: return "battery.50"
        case 65..<90: return "battery.75"
        default: return "battery.100"
        }
    }

    // MARK: - Qadamlar

    private var stepsCard: some View {
        let steps = store.today["steps"] ?? 0
        let progress = goalSteps > 0 ? steps / Double(goalSteps) : 0
        return HStack(spacing: 20) {
            ZStack {
                ProgressRing(progress: progress, color: .steps, lineWidth: 14)
                    .frame(width: 110, height: 110)
                VStack(spacing: 0) {
                    Image(systemName: "figure.walk").foregroundStyle(Color.steps)
                    Text("\(Int(min(progress, 9.99) * 100))%")
                        .font(.headline.monospacedDigit())
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("Qadamlar").font(.subheadline).foregroundStyle(.secondary)
                Text(Fmt.number(steps))
                    .font(.system(size: 38, weight: .bold, design: .rounded))
                    .monospacedDigit()
                Text("Maqsad: \(Fmt.number(Double(goalSteps)))")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .card()
    }

    // MARK: - Uyqu

    private var sleepCard: some View {
        let night = db.sleepNights(days: 2).last
        let deep = night?.deep ?? store.today["deepSleepMin"] ?? 0
        let light = night?.light ?? store.today["lightSleepMin"] ?? 0
        let rem = night?.rem ?? 0
        let awake = night?.awake ?? 0
        let total = deep + light + rem
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Uyqu", systemImage: "moon.zzz.fill")
                    .font(.headline)
                    .foregroundStyle(Color.sleepDeep)
                Spacer()
                Text(total > 0 ? Fmt.minutes(total) : "—")
                    .font(.title3.weight(.semibold))
            }
            if total > 0 {
                GeometryReader { geo in
                    HStack(spacing: 2) {
                        segment(deep, total: total + awake, color: .sleepDeep, width: geo.size.width)
                        segment(light, total: total + awake, color: .sleepLight, width: geo.size.width)
                        segment(rem, total: total + awake, color: .sleepRem, width: geo.size.width)
                        segment(awake, total: total + awake, color: .sleepAwake, width: geo.size.width)
                    }
                }
                .frame(height: 12)
                HStack(spacing: 14) {
                    legend("Chuqur", deep, .sleepDeep)
                    legend("Yengil", light, .sleepLight)
                    if rem > 0 { legend("REM", rem, .sleepRem) }
                    if awake > 0 { legend("Uyg'oq", awake, .sleepAwake) }
                }
            } else {
                Text("Uyqu ma'lumoti hali yo'q. Soatni kechasi taqib yuring va ertalab sinxronlang.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .card()
    }

    private func segment(_ value: Double, total: Double, color: Color, width: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 3)
            .fill(color)
            .frame(width: total > 0 ? max(0, width * value / total - 2) : 0)
    }

    private func legend(_ title: String, _ minutes: Double, _ color: Color) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text("\(title) \(Fmt.minutes(minutes))")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Ob-havo

    private var weatherCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Ob-havo", systemImage: "cloud.sun.fill")
                    .font(.headline)
                    .foregroundStyle(Color.oxygen)
                Spacer()
                Button {
                    WeatherService.shared.updateAndSend(silent: false)
                } label: {
                    if weather.busy {
                        ProgressView()
                    } else {
                        Label("Soatga yuborish", systemImage: "paperplane")
                            .font(.footnote)
                    }
                }
                .disabled(!store.isReady || weather.busy)
            }
            if let w = weather.current {
                HStack(spacing: 14) {
                    Image(systemName: WeatherService.symbol(w.type))
                        .symbolRenderingMode(.multicolor)
                        .font(.system(size: 40))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(w.temp)°  \(w.description)").font(.title3.weight(.semibold))
                        Text("\(w.city.isEmpty ? "Joriy joy" : w.city) · min \(w.min)° / max \(w.max)°")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 14) {
                        ForEach(Array(w.forecast.enumerated()), id: \.offset) { i, day in
                            VStack(spacing: 4) {
                                Text(dayName(offset: i)).font(.caption2).foregroundStyle(.secondary)
                                Image(systemName: WeatherService.symbol(day.type))
                                    .symbolRenderingMode(.multicolor)
                                Text("\(day.max)°").font(.caption.weight(.semibold))
                                Text("\(day.min)°").font(.caption2).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                Text("Yangilandi: \(Fmt.relative(w.updated))")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            } else {
                Text("Soat ulanganda ob-havo avtomatik yuboriladi (joylashuvga ruxsat kerak).")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .card()
    }

    private func dayName(offset: Int) -> String {
        if offset == 0 { return "Bugun" }
        let date = Calendar.current.date(byAdding: .day, value: offset, to: Date()) ?? Date()
        let names = ["Ya", "Du", "Se", "Ch", "Pa", "Ju", "Sh"]
        return names[Calendar.current.component(.weekday, from: date) - 1]
    }

    // MARK: - Matnlar

    private var heartRateText: String {
        if let hr = store.latest["hr"], hr > 0 { return "\(Int(hr))" }
        if let s = db.latest("hr") { return "\(Int(s.value))" }
        if let avg = store.today["avgBPM"], avg > 0 { return "\(Int(avg))" }
        return "—"
    }

    private var spo2Text: String {
        if let v = store.latest["spo2"], v > 0 { return "\(Int(v))" }
        if let s = db.latest("spo2") { return "\(Int(s.value))" }
        return "—"
    }

    private var bloodPressureText: String? {
        if let sys = store.latest["sys"], let dia = store.latest["dia"], sys > 0 {
            return "\(Int(sys))/\(Int(dia))"
        }
        if let s = db.latest("bp"), let dia = s.value2 {
            return "\(Int(s.value))/\(Int(dia))"
        }
        return nil
    }
}
