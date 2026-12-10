import SwiftUI

// MARK: - Bildirishnomalar

struct NotificationsView: View {
    @EnvironmentObject var store: WatchStore
    @State private var catalog: [[String: String]] = []
    @State private var enabled = Set<String>()
    @State private var loaded = false

    var body: some View {
        List {
            Section {
                NotReadyHint()
                ForEach(catalog, id: \.self) { app in
                    let id = app["id"] ?? ""
                    Toggle(app["name"] ?? id, isOn: Binding(
                        get: { enabled.contains(id) },
                        set: { on in
                            if on { enabled.insert(id) } else { enabled.remove(id) }
                            save()
                        }))
                }
                if loaded && catalog.isEmpty {
                    Text("Soat ilovalar ro'yxatini bermadi. Soat ulanganini tekshiring.")
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("Qaysi ilovalar soatga kelsin")
            } footer: {
                Text("iPhone'da bildirishnomalar soatga Bluetooth (ANCS) orqali keladi. Agar kelmasa: iPhone Sozlamalar → Bluetooth → soat yonidagi (i) → «Tizim bildirishnomalarini ulashish»ni yoqing. Shuningdek har bir ilovaning o'z bildirishnomalari iPhone'da yoqilgan bo'lishi kerak.")
            }
            Section {
                Button("Hammasini yoqish") {
                    enabled = Set(catalog.compactMap { $0["id"] })
                    save()
                }
                Button("Hammasini o'chirish", role: .destructive) {
                    enabled = []
                    save()
                }
            }
            .disabled(!store.isReady)
        }
        .navigationTitle("Bildirishnomalar")
        .onAppear(perform: load)
    }

    private func load() {
        catalog = FCBridge.notificationAppCatalog()
        FCBridge.fetchEnabledNotificationApps { ok, ids in
            if ok, let ids { enabled = Set(ids) }
            loaded = true
        }
    }

    private func save() {
        FCBridge.setEnabledNotificationApps(Array(enabled), completion: store.done("Saqlandi"))
    }
}

// MARK: - Eslatmalar (umumiy)

enum ReminderKind: String {
    case sedentary, drink, wristWake, dnd, healthMonitor

    var title: String {
        switch self {
        case .sedentary: return "Harakatsizlik eslatmasi"
        case .drink: return "Suv ichish eslatmasi"
        case .wristWake: return "Bilakni ko'tarib yoqish"
        case .dnd: return "Bezovta qilmaslik"
        case .healthMonitor: return "Avtomatik o'lchov"
        }
    }

    var explanation: String {
        switch self {
        case .sedentary: return "Uzoq vaqt qimirlamay o'tirsangiz, soat tebranib turishni eslatadi."
        case .drink: return "Belgilangan oraliqda suv ichishni eslatadi."
        case .wristWake: return "Bilakni ko'targaningizda ekran o'zi yonadi. Faqat belgilangan vaqt oralig'ida ishlaydi."
        case .dnd: return "Yoqilganda soat bildirishnomalarda tebranmaydi. Jadval bo'yicha ham yoqish mumkin."
        case .healthMonitor: return "Soat puls (va qo'llasa SpO2) ni belgilangan oraliqda o'zi o'lchab turadi. Oraliq qisqa bo'lsa batareya tezroq tugaydi."
        }
    }

    var hasInterval: Bool { self == .sedentary || self == .drink || self == .healthMonitor }

    var intervalOptions: [Int] {
        switch self {
        case .healthMonitor: return [5, 10, 15, 30, 60]
        default: return [30, 45, 60, 90, 120]
        }
    }
}

struct ReminderView: View {
    @EnvironmentObject var store: WatchStore
    let kind: ReminderKind

    @State private var on = false
    @State private var begin = 8 * 60
    @State private var end = 22 * 60
    @State private var interval = 60
    @State private var lunchOff = false
    @State private var periodOn = false
    @State private var loaded = false

    private var intervalAllowed: Bool {
        switch kind {
        case .sedentary: return FCBridge.firmwareFlag("allowSetLSRInterval")
        case .healthMonitor: return FCBridge.firmwareFlag("allowSetHealthMonitorInterval")
        case .drink: return true
        default: return false
        }
    }

    var body: some View {
        Form {
            Section {
                NotReadyHint()
                Toggle(kind == .dnd ? "Hozir yoqilgan" : "Yoqilgan", isOn: $on)
                if kind == .dnd {
                    Toggle("Jadval bo'yicha", isOn: $periodOn)
                }
            } footer: {
                Text(kind.explanation)
            }

            if kind != .dnd || periodOn {
                Section("Vaqt oralig'i") {
                    DatePicker("Boshlanishi", selection: $begin.asTime(), displayedComponents: .hourAndMinute)
                    DatePicker("Tugashi", selection: $end.asTime(), displayedComponents: .hourAndMinute)
                }
            }

            if kind.hasInterval && intervalAllowed {
                Section("Oraliq") {
                    Picker("Har", selection: $interval) {
                        ForEach(kind.intervalOptions.contains(interval) ? kind.intervalOptions : kind.intervalOptions + [interval],
                                id: \.self) { m in
                            Text("\(m) daqiqada").tag(m)
                        }
                    }
                }
            }

            if kind == .sedentary {
                Section {
                    Toggle("Tushlik vaqtida (12:00–14:00) eslatmaslik", isOn: $lunchOff)
                }
            }

            Section {
                Button {
                    save()
                } label: {
                    Label("Soatga saqlash", systemImage: "checkmark.circle.fill")
                        .frame(maxWidth: .infinity)
                }
                .disabled(!store.isReady)
            }
        }
        .navigationTitle(kind.title)
        .onAppear(perform: load)
    }

    private func load() {
        FCBridge.fetchReminder(kind.rawValue) { ok, values in
            guard ok, let v = values else { loaded = true; return }
            on = v["on"]?.boolValue ?? false
            begin = v["begin"]?.intValue ?? begin
            end = v["end"]?.intValue ?? end
            if let i = v["interval"]?.intValue, i > 0 { interval = i }
            lunchOff = v["lunchOff"]?.boolValue ?? false
            periodOn = v["periodOn"]?.boolValue ?? false
            loaded = true
        }
    }

    private func save() {
        let values: [String: NSNumber] = [
            "on": NSNumber(value: on),
            "begin": NSNumber(value: begin),
            "end": NSNumber(value: end),
            "interval": NSNumber(value: interval),
            "lunchOff": NSNumber(value: lunchOff),
            "periodOn": NSNumber(value: periodOn),
        ]
        FCBridge.setReminder(kind.rawValue, values: values, completion: store.done("Saqlandi"))
    }
}

// MARK: - Budilniklar

struct AlarmItem: Identifiable, Hashable {
    let id = UUID()
    var hour: Int
    var minute: Int
    var cycle: Int
    var label: String
    var on: Bool

    var minutes: Int {
        get { hour * 60 + minute }
        set { hour = newValue / 60; minute = newValue % 60 }
    }

    var repeatText: String {
        if cycle == 0 { return "Bir marta" }
        if cycle == 0b0011111 { return "Ish kunlari" }
        if cycle == 0b1100000 { return "Dam olish kunlari" }
        if cycle == 0b1111111 { return "Har kuni" }
        let names = ["Du", "Se", "Ch", "Pa", "Ju", "Sh", "Ya"]
        return names.enumerated().filter { cycle & (1 << $0.offset) != 0 }.map(\.element).joined(separator: ", ")
    }
}

struct AlarmsView: View {
    @EnvironmentObject var store: WatchStore
    @State private var alarms: [AlarmItem] = []
    @State private var editing: AlarmItem?
    @State private var isNew = false

    var body: some View {
        List {
            Section {
                NotReadyHint()
                ForEach($alarms) { $alarm in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(Fmt.hhmm(alarm.minutes))
                                .font(.system(size: 34, weight: .light, design: .rounded))
                                .monospacedDigit()
                            Text([alarm.label, alarm.repeatText].filter { !$0.isEmpty }.joined(separator: " · "))
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Toggle("", isOn: $alarm.on)
                            .labelsHidden()
                            .onChange(of: alarm.on) { _ in save() }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        isNew = false
                        editing = alarm
                    }
                }
                .onDelete { idx in
                    alarms.remove(atOffsets: idx)
                    save()
                }
                if alarms.isEmpty {
                    Text("Budilnik yo'q").foregroundStyle(.secondary)
                }
            } footer: {
                Text("Soat ko'pi bilan 8 ta budilnikni saqlaydi. O'chirish uchun chapga suring.")
            }
        }
        .navigationTitle("Budilniklar")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    isNew = true
                    editing = AlarmItem(hour: 7, minute: 0, cycle: 0b0011111, label: "", on: true)
                } label: {
                    Image(systemName: "plus")
                }
                .disabled(alarms.count >= 8 || !store.isReady)
            }
        }
        .sheet(item: $editing) { item in
            AlarmEditor(alarm: item) { result in
                if isNew {
                    alarms.append(result)
                } else if let i = alarms.firstIndex(where: { $0.id == item.id }) {
                    alarms[i] = result
                }
                alarms.sort { $0.minutes < $1.minutes }
                save()
            }
        }
        .onAppear(perform: load)
        .onChange(of: store.configVersion) { _ in load() }
    }

    private func load() {
        FCBridge.fetchAlarms { ok, list in
            guard ok else { return }
            alarms = list.map { d in
                AlarmItem(hour: (d["hour"] as? NSNumber)?.intValue ?? 0,
                          minute: (d["minute"] as? NSNumber)?.intValue ?? 0,
                          cycle: (d["cycle"] as? NSNumber)?.intValue ?? 0,
                          label: d["label"] as? String ?? "",
                          on: (d["on"] as? NSNumber)?.boolValue ?? false)
            }.sorted { $0.minutes < $1.minutes }
        }
    }

    private func save() {
        let payload: [[String: Any]] = alarms.map {
            ["hour": $0.hour, "minute": $0.minute, "cycle": $0.cycle, "label": $0.label, "on": $0.on]
        }
        FCBridge.sendAlarms(payload, completion: store.done("Budilniklar soatga yuborildi"))
    }
}

struct AlarmEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State var alarm: AlarmItem
    let onSave: (AlarmItem) -> Void

    private let days = ["Du", "Se", "Ch", "Pa", "Ju", "Sh", "Ya"]

    var body: some View {
        NavigationStack {
            Form {
                DatePicker("Vaqt", selection: $alarm.minutes.asTime(), displayedComponents: .hourAndMinute)
                    .datePickerStyle(.wheel)
                    .labelsHidden()
                    .frame(maxWidth: .infinity)
                Section("Takrorlash") {
                    HStack(spacing: 6) {
                        ForEach(0..<7, id: \.self) { i in
                            let isOn = alarm.cycle & (1 << i) != 0
                            Button(days[i]) {
                                alarm.cycle ^= (1 << i)
                            }
                            .font(.footnote.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 36)
                            .background(isOn ? Color.brand : Color.secondary.opacity(0.15),
                                        in: RoundedRectangle(cornerRadius: 9))
                            .foregroundStyle(isOn ? .white : .primary)
                            .buttonStyle(.plain)
                        }
                    }
                    Text(alarm.repeatText).font(.footnote).foregroundStyle(.secondary)
                }
                Section("Nomi") {
                    TextField("Masalan: Ishga", text: $alarm.label)
                        .onChange(of: alarm.label) { text in
                            if text.utf8.count > 30 { alarm.label = String(text.prefix(15)) }
                        }
                }
            }
            .navigationTitle("Budilnik")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Bekor") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Saqlash") {
                        onSave(alarm)
                        dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - Ekran va tebranish

struct DisplayView: View {
    @EnvironmentObject var store: WatchStore
    @State private var brightnessValues: [Int] = []
    @State private var vibrationValues: [Int] = []
    @State private var screenValues: [Int] = []
    @State private var brightness = 0
    @State private var vibration = 0
    @State private var screenOn = 0
    @State private var loaded = false

    var body: some View {
        Form {
            NotReadyHint()
            if !brightnessValues.isEmpty {
                Section("Yorqinlik") {
                    Picker("Daraja", selection: $brightness) {
                        ForEach(brightnessValues.indices, id: \.self) { i in Text("\(i + 1)").tag(i) }
                    }
                    .pickerStyle(.segmented)
                }
            }
            if !screenValues.isEmpty {
                Section("Ekran yonib turish vaqti") {
                    Picker("Vaqt", selection: $screenOn) {
                        ForEach(screenValues.indices, id: \.self) { i in Text("\(screenValues[i]) s").tag(i) }
                    }
                    .pickerStyle(.segmented)
                }
            }
            if !vibrationValues.isEmpty {
                Section("Tebranish kuchi") {
                    Picker("Daraja", selection: $vibration) {
                        ForEach(vibrationValues.indices, id: \.self) { i in
                            Text(i == 0 ? "O'chiq" : "\(i)").tag(i)
                        }
                    }
                    .pickerStyle(.segmented)
                }
            }
            if loaded && brightnessValues.isEmpty && vibrationValues.isEmpty && screenValues.isEmpty {
                Text("Bu soat ekran sozlamalarini ilova orqali o'zgartirishni qo'llamaydi. Soatning o'z Sozlamalar menyusidan foydalaning.")
                    .foregroundStyle(.secondary)
            }
            Section {
                Button {
                    FCBridge.setScreenAndVibration([
                        "brightnessLevel": NSNumber(value: brightness + 1),
                        "screenOnLevel": NSNumber(value: screenOn + 1),
                        "vibrationLevel": NSNumber(value: vibration),
                    ], completion: store.done("Ekran sozlamalari saqlandi"))
                } label: {
                    Label("Soatga saqlash", systemImage: "checkmark.circle.fill").frame(maxWidth: .infinity)
                }
                .disabled(!store.isReady || !loaded)
            }
        }
        .navigationTitle("Ekran va tebranish")
        .onAppear(perform: load)
    }

    private func load() {
        FCBridge.fetchScreenAndVibration { ok, values in
            loaded = true
            guard ok, let v = values else { return }
            func ints(_ key: String) -> [Int] { (v[key] as? [NSNumber])?.map(\.intValue) ?? [] }
            brightnessValues = ints("brightnessValues")
            vibrationValues = ints("vibrationValues")
            screenValues = ints("screenOnValues")
            if let cur = (v["brightness"] as? NSNumber)?.intValue {
                brightness = brightnessValues.firstIndex(of: cur) ?? max(0, brightnessValues.count / 2)
            }
            if let cur = (v["vibration"] as? NSNumber)?.intValue {
                vibration = vibrationValues.firstIndex(of: cur) ?? max(0, vibrationValues.count / 2)
            }
            if let cur = (v["screenOn"] as? NSNumber)?.intValue {
                screenOn = screenValues.firstIndex(of: cur) ?? 0
            }
        }
    }
}

// MARK: - Afzalliklar

struct PreferencesView: View {
    @EnvironmentObject var store: WatchStore
    @State private var prefs: [String: Bool] = [:]
    @State private var loaded = false

    private struct PrefItem: Identifiable {
        let key: String
        let title: String
        let icon: String
        var id: String { key }
    }

    private let items: [PrefItem] = [
        PrefItem(key: "show12Hours", title: "12 soatlik vaqt formati", icon: "clock"),
        PrefItem(key: "imperial", title: "Ingliz birliklari (mil, funt)", icon: "ruler"),
        PrefItem(key: "fahrenheit", title: "Harorat Farengeytda", icon: "thermometer.medium"),
        PrefItem(key: "rightHand", title: "Soat o'ng qo'lda", icon: "hand.point.right"),
        PrefItem(key: "weatherPush", title: "Soatda ob-havoni ko'rsatish", icon: "cloud.sun"),
        PrefItem(key: "vibrateOnDisconnect", title: "Telefon uzilsa tebranish", icon: "iphone.slash"),
        PrefItem(key: "enhancedDetection", title: "Kuchaytirilgan taqish aniqlash", icon: "sensor.tag.radiowaves.forward"),
    ]

    var body: some View {
        Form {
            Section {
                NotReadyHint()
                ForEach(items) { item in
                    Toggle(isOn: Binding(get: { prefs[item.key] ?? false },
                                         set: { prefs[item.key] = $0; save() })) {
                        Label(item.title, systemImage: item.icon)
                    }
                }
            } footer: {
                Text("Ba'zi soatlar hamma bandni qo'llamaydi — unda o'zgarish soatda ko'rinmaydi.")
            }
            .disabled(!store.isReady || !loaded)
        }
        .navigationTitle("Vaqt va birliklar")
        .onAppear {
            FCBridge.fetchPreferences { ok, values in
                if ok, let values { prefs = values.mapValues(\.boolValue) }
                loaded = true
            }
        }
    }

    private func save() {
        FCBridge.setPreferences(prefs.mapValues { NSNumber(value: $0) }, completion: store.done("Saqlandi"))
    }
}

// MARK: - Til

struct LanguageView: View {
    @EnvironmentObject var store: WatchStore
    @State private var codes: [Int] = []
    @State private var current = -1
    @State private var fromWatch = false

    var body: some View {
        List {
            Section {
                NotReadyHint()
                ForEach(codes, id: \.self) { code in
                    Button {
                        FCBridge.setLanguage(code, completion: store.done("Soat tili: \(Names.language(code))"))
                        current = code
                        store.preferredLanguage = code
                    } label: {
                        HStack {
                            Text(Names.language(code)).foregroundStyle(.primary)
                            Spacer()
                            if code == current {
                                Image(systemName: "checkmark").foregroundStyle(Color.brand)
                            }
                        }
                    }
                }
            } footer: {
                Text(fromWatch
                     ? "Ro'yxat soatning o'zidan olindi."
                     : "Soat qo'llaydigan tillar ro'yxatini bermadi — asosiy tillar ko'rsatilgan. Soat qo'llamaydigan til tanlansa, u inglizchada qoladi.")
            }
            .disabled(!store.isReady)
        }
        .navigationTitle("Soat tili")
        .onAppear {
            current = store.preferredLanguage
            FCBridge.fetchSupportedLanguages { list in
                let watchCodes = list.map(\.intValue)
                fromWatch = !watchCodes.isEmpty
                codes = fromWatch ? watchCodes.sorted { Names.language($0) < Names.language($1) } : Names.defaultLanguageCodes
            }
            FCBridge.fetchLanguage { code in
                if code >= 0 { current = code }
            }
        }
    }
}

// MARK: - Siferblatlar

struct WatchFacesView: View {
    @EnvironmentObject var store: WatchStore
    @State private var slots: [[String: NSNumber]] = []
    @State private var current = -1
    @State private var loaded = false

    var body: some View {
        List {
            Section {
                NotReadyHint()
                ForEach(visibleSlots, id: \.self) { slot in
                    let index = slot["index"]?.intValue ?? 0
                    Button {
                        FCBridge.switchWatchface(slot: index) { ok, error in
                            if ok { current = index }
                            store.done("Siferblat almashtirildi")(ok, error)
                        }
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: index == current ? "applewatch.watchface" : "applewatch")
                                .font(.title2)
                                .foregroundStyle(index == current ? Color.brand : .secondary)
                                .frame(width: 36)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Siferblat \(index + 1)").foregroundStyle(.primary)
                                Text(slotDescription(slot))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if index == current {
                                Text("Joriy")
                                    .font(.caption.bold())
                                    .foregroundStyle(Color.brand)
                            }
                        }
                    }
                }
                if loaded && slots.isEmpty {
                    Text("Soat siferblatlar ro'yxatini bermadi.").foregroundStyle(.secondary)
                }
            } header: {
                Text("Soatdagi siferblatlar")
            } footer: {
                Text("Bu yerda soatda allaqachon o'rnatilgan siferblatlar orasida almashtirasiz. O'z rasmingizdan siferblat yasash soat chipiga bog'liq — «Qurilma ma'lumoti» hisobotidan keyin qo'shiladi.")
            }
            .disabled(!store.isReady)
        }
        .navigationTitle("Siferblatlar")
        .onAppear(perform: load)
        .onChange(of: store.configVersion) { _ in load() }
    }

    private var visibleSlots: [[String: NSNumber]] {
        slots.filter { !($0["hidden"]?.boolValue ?? false) }
    }

    private func slotDescription(_ slot: [String: NSNumber]) -> String {
        let type = slot["type"]?.intValue ?? 0
        let number = slot["number"]?.intValue ?? 0
        let kind = type == 0 ? "O'rnatilgan" : "Almashtiriladigan joy"
        return number > 0 ? "\(kind) · №\(number)" : kind
    }

    private func load() {
        FCBridge.fetchWatchfaces { ok, cur, list in
            loaded = true
            guard ok else { return }
            slots = list
            current = cur
        }
    }
}

// MARK: - Qurilma ma'lumoti

struct DeviceInfoView: View {
    @EnvironmentObject var store: WatchStore

    var body: some View {
        let rows = FCBridge.deviceInfoRows()
        let features = FCBridge.hardwareFeatureNames()
        let flags = FCBridge.firmwareFlags()
        List {
            Section("Qurilma") {
                ForEach(rows, id: \.self) { row in
                    HStack {
                        Text(row.first ?? "")
                        Spacer()
                        Text(row.last ?? "")
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.trailing)
                            .textSelection(.enabled)
                    }
                }
            }
            Section("Apparat imkoniyatlari") {
                if features.isEmpty {
                    Text("Soat ulangandan keyin ko'rinadi").foregroundStyle(.secondary)
                }
                ForEach(features, id: \.self) { name in
                    Label(name, systemImage: "checkmark.seal.fill")
                }
            }
            Section {
                DisclosureGroup("Barcha proshivka bayroqlari (\(flags.filter { ($0["value"] as? Bool) == true }.count) ta yoqilgan)") {
                    ForEach(Array(flags.enumerated()), id: \.offset) { _, flag in
                        HStack {
                            Text(flag["name"] as? String ?? "").font(.caption.monospaced())
                            Spacer()
                            Image(systemName: (flag["value"] as? Bool) == true ? "checkmark.circle.fill" : "minus.circle")
                                .foregroundStyle((flag["value"] as? Bool) == true ? .green : .secondary)
                        }
                    }
                }
            } footer: {
                Text("Bu hisobotni yuborsangiz, keyingi bosqichda aynan shu soat qo'llaydigan funksiyalarni qo'shamiz.")
            }
            Section {
                ShareLink(item: report(rows: rows, features: features, flags: flags)) {
                    Label("Hisobotni ulashish", systemImage: "square.and.arrow.up")
                }
                NavigationLink {
                    LogView()
                } label: {
                    Label("Aloqa jurnali", systemImage: "list.bullet.rectangle")
                }
            }
        }
        .navigationTitle("Qurilma ma'lumoti")
    }

    private func report(rows: [[String]], features: [String], flags: [[String: Any]]) -> String {
        var lines = ["Soatim — qurilma hisoboti", "Sana: \(Fmt.dateTime.string(from: Date()))", ""]
        lines += rows.map { "\($0.first ?? ""): \($0.last ?? "")" }
        lines.append("")
        lines.append("Apparat: " + (features.isEmpty ? "—" : features.joined(separator: ", ")))
        lines.append("")
        lines.append("Yoqilgan bayroqlar:")
        lines += flags.filter { ($0["value"] as? Bool) == true }.compactMap { $0["name"] as? String }
        return lines.joined(separator: "\n")
    }
}

// MARK: - Jurnal

struct LogView: View {
    @EnvironmentObject var store: WatchStore

    var body: some View {
        List {
            ForEach(store.logs.reversed()) { line in
                VStack(alignment: .leading, spacing: 2) {
                    Text(Fmt.time.string(from: line.time))
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                    Text(line.text)
                        .font(.caption.monospaced())
                        .foregroundStyle(line.isError ? .red : .primary)
                        .textSelection(.enabled)
                }
            }
        }
        .navigationTitle("Aloqa jurnali")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                ShareLink(item: store.logs.map { "\(Fmt.time.string(from: $0.time)) \($0.text)" }.joined(separator: "\n")) {
                    Image(systemName: "square.and.arrow.up")
                }
            }
        }
    }
}
