import SwiftUI

// MARK: - Ranglar

extension Color {
    static let brand = Color(red: 0.07, green: 0.62, blue: 0.53)       // yashil-feruza
    static let heart = Color(red: 0.93, green: 0.27, blue: 0.33)
    static let oxygen = Color(red: 0.22, green: 0.55, blue: 0.95)
    static let sleepDeep = Color(red: 0.32, green: 0.27, blue: 0.80)
    static let sleepLight = Color(red: 0.56, green: 0.53, blue: 0.95)
    static let sleepRem = Color(red: 0.20, green: 0.70, blue: 0.85)
    static let sleepAwake = Color(red: 0.98, green: 0.69, blue: 0.20)
    static let steps = Color(red: 0.98, green: 0.52, blue: 0.16)
}

// MARK: - Karta (iOS 26 da Liquid Glass, eski tizimlarda oddiy karta)

struct CardModifier: ViewModifier {
    private let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)

    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            content
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassEffect(.regular, in: shape)
        } else {
            classic(content)
        }
        #else
        classic(content)
        #endif
    }

    private func classic(_ content: Content) -> some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(uiColor: .secondarySystemGroupedBackground))
            .clipShape(shape)
    }
}

extension View {
    func card() -> some View { modifier(CardModifier()) }

    /// Asosiy tugma: iOS 26 da «glassProminent», oldingi tizimlarda «borderedProminent».
    @ViewBuilder
    func primaryAction() -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            self.buttonStyle(.glassProminent)
        } else {
            self.buttonStyle(.borderedProminent)
        }
        #else
        self.buttonStyle(.borderedProminent)
        #endif
    }

    /// Ikkinchi darajali tugma: iOS 26 da «glass», oldingi tizimlarda «bordered».
    @ViewBuilder
    func secondaryAction() -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            self.buttonStyle(.glass)
        } else {
            self.buttonStyle(.bordered)
        }
        #else
        self.buttonStyle(.bordered)
        #endif
    }

    /// Ekranlar uchun yumshoq rangli fon (shisha kartalar ostida chuqurlik beradi).
    func screenBackground() -> some View {
        background(
            LinearGradient(colors: [Color.brand.opacity(0.22), Color.oxygen.opacity(0.10),
                                    Color(uiColor: .systemGroupedBackground)],
                           startPoint: .topLeading, endPoint: .center)
                .ignoresSafeArea()
        )
    }
}

struct StatTile: View {
    let icon: String
    let color: Color
    let title: String
    let value: String
    var unit: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: icon)
                .font(.footnote.weight(.medium))
                .foregroundStyle(color)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value)
                    .font(.title2.weight(.semibold))
                    .monospacedDigit()
                if !unit.isEmpty {
                    Text(unit)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .card()
    }
}

/// Qadamlar uchun halqa ko'rinishidagi jarayon.
struct ProgressRing: View {
    let progress: Double
    let color: Color
    var lineWidth: CGFloat = 12

    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.18), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(1, max(0, progress)))
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.6), value: progress)
        }
    }
}

/// Yuqoridan chiqadigan qisqa xabar.
struct BannerView: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.subheadline.weight(.medium))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.ultraThinMaterial, in: Capsule())
            .shadow(color: .black.opacity(0.12), radius: 8, y: 3)
            .padding(.horizontal, 20)
    }
}

/// Ulanmagan holatda ko'rsatiladigan eslatma.
struct NotReadyHint: View {
    @EnvironmentObject var store: WatchStore

    var body: some View {
        if !store.isReady {
            Label("Soat ulanmagan — sozlamalar soatga yuborilmaydi", systemImage: "exclamationmark.triangle")
                .font(.footnote)
                .foregroundStyle(.orange)
        }
    }
}

// MARK: - Vaqt yordamchilari

extension Binding where Value == Int {
    /// Yarim tundan boshlab daqiqalar <-> Date (DatePicker uchun).
    func asTime() -> Binding<Date> {
        Binding<Date>(
            get: {
                Calendar.current.startOfDay(for: Date()).addingTimeInterval(TimeInterval(self.wrappedValue * 60))
            },
            set: { date in
                let c = Calendar.current.dateComponents([.hour, .minute], from: date)
                self.wrappedValue = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            })
    }
}

enum Fmt {
    static func minutes(_ m: Double) -> String {
        let total = Int(m.rounded())
        let h = total / 60
        let mm = total % 60
        if h == 0 { return "\(mm) daq" }
        return mm == 0 ? "\(h) soat" : "\(h) soat \(mm) daq"
    }

    static func hhmm(_ minutes: Int) -> String {
        String(format: "%02d:%02d", minutes / 60, minutes % 60)
    }

    static func number(_ v: Double) -> String {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.groupingSeparator = " "
        f.maximumFractionDigits = 0
        return f.string(from: NSNumber(value: v)) ?? "\(Int(v))"
    }

    static func km(_ meters: Double) -> String {
        String(format: "%.2f", meters / 1000)
    }

    static let dayShort: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "uz_Latn_UZ")
        f.dateFormat = "d MMM"
        return f
    }()

    static let dateTime: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "uz_Latn_UZ")
        f.dateFormat = "d MMM, HH:mm"
        return f
    }()

    static let time: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f
    }()

    static func relative(_ date: Date?) -> String {
        guard let date else { return "hali yo'q" }
        let s = Date().timeIntervalSince(date)
        if s < 60 { return "hozirgina" }
        if s < 3600 { return "\(Int(s / 60)) daqiqa oldin" }
        if s < 86400 { return "\(Int(s / 3600)) soat oldin" }
        return dateTime.string(from: date)
    }
}

// MARK: - Nomlar

enum Names {
    static let languages: [Int: String] = [
        0x44: "O'zbekcha", 0x05: "Ruscha", 0x03: "Inglizcha", 0x1e: "Turkcha",
        0x3a: "Qozoqcha", 0x3e: "Qirg'izcha", 0x34: "Ozarbayjoncha", 0x28: "Ukraincha",
        0x30: "Belaruscha", 0x36: "Gruzincha", 0x35: "Armancha", 0x38: "Mo'g'ulcha",
        0x01: "Xitoycha (soddalashgan)", 0x02: "Xitoycha (an'anaviy)", 0x04: "Nemischa",
        0x06: "Ispancha", 0x07: "Portugalcha", 0x08: "Fransuzcha", 0x09: "Yaponcha",
        0x0a: "Arabcha", 0x0b: "Niderlandcha", 0x0c: "Italyancha", 0x0d: "Bengalcha",
        0x0e: "Xorvatcha", 0x0f: "Chexcha", 0x10: "Daniyacha", 0x11: "Yunoncha",
        0x12: "Ibroniycha", 0x13: "Hindcha", 0x14: "Vengercha", 0x15: "Indonezcha",
        0x16: "Koreyscha", 0x17: "Malaycha", 0x18: "Forscha", 0x19: "Polyakcha",
        0x1a: "Rumincha", 0x1b: "Serbcha", 0x1c: "Shvedcha", 0x1d: "Taycha",
        0x1f: "Urducha", 0x20: "Vyetnamcha", 0x2a: "Fincha", 0x25: "Slovakcha",
        0x27: "Bolgarcha", 0x22: "Latishcha", 0x23: "Litvacha", 0x31: "Estoncha",
    ]

    /// Soat qo'llashi mumkin bo'lgan asosiy tillar (soat ro'yxat bermasa).
    static let defaultLanguageCodes = [0x44, 0x05, 0x03, 0x1e, 0x3a, 0x3e, 0x34, 0x28]

    static func language(_ code: Int) -> String {
        languages[code] ?? "Til #\(code)"
    }

    static let workouts: [Int: (String, String)] = [
        0x01: ("Velosiped (tashqarida)", "bicycle"),
        0x05: ("Yugurish (tashqarida)", "figure.run"),
        0x09: ("Yugurish (ichkarida)", "figure.run"),
        0x0d: ("Piyoda yurish", "figure.walk"),
        0x11: ("Tog'ga chiqish", "mountain.2"),
        0x15: ("Basketbol", "basketball"),
        0x19: ("Suzish", "figure.pool.swim"),
        0x1d: ("Badminton", "figure.badminton"),
        0x21: ("Futbol", "soccerball"),
        0x25: ("Elliptik trenajyor", "figure.elliptical"),
        0x29: ("Yoga", "figure.yoga"),
        0x2d: ("Stol tennisi", "figure.table.tennis"),
        0x31: ("Arqon sakrash", "figure.jumprope"),
        0x35: ("Eshkak trenajyori", "figure.rower"),
        0x3d: ("Velotrenajyor", "figure.indoor.cycle"),
        0x41: ("Erkin mashg'ulot", "figure.mixed.cardio"),
        0x45: ("Tennis", "tennisball"),
        0x55: ("Erkin sport", "figure.mixed.cardio"),
        0x59: ("Kuch mashqlari", "dumbbell"),
        0x5d: ("Yurish (ichkarida)", "figure.walk"),
        0x61: ("Velosiped (ichkarida)", "figure.indoor.cycle"),
        0x69: ("Raqs", "figure.dance"),
        0x7d: ("Voleybol", "volleyball"),
        0x85: ("Sayr (piyoda)", "figure.hiking"),
        0x91: ("HIIT", "figure.highintensity.intervaltraining"),
        0x99: ("Tog' yo'lida yugurish", "figure.run"),
        0xad: ("Pilates", "figure.pilates"),
        0xc9: ("Kikboksing", "figure.kickboxing"),
        0x010d: ("Zinapoyadan chiqish", "figure.stairs"),
        0x011d: ("Boks", "figure.boxing"),
    ]

    static func workout(_ type: Int) -> (String, String) {
        workouts[type] ?? ("Mashg'ulot #\(type)", "figure.mixed.cardio")
    }
}
