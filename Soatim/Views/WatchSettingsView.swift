import SwiftUI

/// «Soat» yorlig'i: soatning barcha sozlamalari.
struct WatchSettingsView: View {
    @EnvironmentObject var store: WatchStore
    @Binding var showConnect: Bool

    enum Pending: Identifiable {
        case reboot, powerOff, reset, unbind
        var id: Int { hashValue }
    }

    @State private var pending: Pending?
    @ObservedObject private var live = LiveActivityManager.shared

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 14) {
                        Image(systemName: "applewatch.watchface")
                            .font(.system(size: 36))
                            .foregroundStyle(Color.brand)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(store.deviceName).font(.headline)
                            Text(store.phase.title + (store.battery.map { " · \($0)%" } ?? ""))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if !store.isReady {
                            Button("Ulash") { showConnect = true }
                                .primaryAction()
                        }
                    }
                    .padding(.vertical, 4)
                    NavigationLink {
                        DeviceInfoView()
                    } label: {
                        Label("Qurilma ma'lumoti va imkoniyatlari", systemImage: "info.circle")
                    }
                }

                Section("Asosiy") {
                    link("Bildirishnomalar", "bell.badge.fill", .red) { NotificationsView() }
                    link("Budilniklar", "alarm.fill", .orange) { AlarmsView() }
                    link("Siferblatlar", "square.grid.2x2.fill", .purple) { WatchFacesView() }
                    link("Harakatsizlik eslatmasi", "figure.stand", .green) { ReminderView(kind: .sedentary) }
                    link("Suv ichish eslatmasi", "drop.fill", .cyan) { ReminderView(kind: .drink) }
                }

                Section("Sog'liq") {
                    link("Avtomatik o'lchov (puls, SpO2)", "heart.text.square.fill", .heart) { ReminderView(kind: .healthMonitor) }
                    link("Hozir o'lchash", "waveform.path.ecg", .pink) { MeasureView() }
                }

                Section("Ekran va rejimlar") {
                    link("Ekran yorqinligi va tebranish", "sun.max.fill", .yellow) { DisplayView() }
                    link("Bilakni ko'tarib yoqish", "hand.raised.fill", .blue) { ReminderView(kind: .wristWake) }
                    link("Bezovta qilmaslik", "moon.fill", .indigo) { ReminderView(kind: .dnd) }
                    link("Vaqt formati va birliklar", "clock.fill", .gray) { PreferencesView() }
                    link("Soat tili", "globe", .teal) { LanguageView() }
                }

                Section {
                    Toggle(isOn: Binding(get: { live.enabled },
                                         set: { live.setEnabled($0) })) {
                        Label("Dynamic Island", systemImage: "capsule.fill")
                    }
                    Toggle(isOn: Binding(get: { store.autoWeather }, set: { store.autoWeather = $0 })) {
                        Label("Ob-havoni avtomatik yuborish", systemImage: "cloud.sun.fill")
                    }
                    Button {
                        FCBridge.syncTime(completion: store.done("Vaqt soatga yuborildi"))
                    } label: {
                        Label("Vaqtni hozir sinxronlash", systemImage: "clock.arrow.2.circlepath")
                    }
                    .disabled(!store.isReady)
                } header: {
                    Text("iPhone bilan bog'liq")
                } footer: {
                    Text("Dynamic Island'da soat holati (batareya, qadamlar, puls, qidiruv) ko'rinadi. Dynamic Island bo'lmagan iPhone'larda u qulflangan ekranda chiqadi.")
                }

                Section("Boshqarish") {
                    Button { pending = .reboot } label: {
                        Label("Soatni qayta yuklash", systemImage: "arrow.counterclockwise")
                    }
                    Button { pending = .powerOff } label: {
                        Label("Soatni o'chirish", systemImage: "power")
                    }
                    Button(role: .destructive) { pending = .reset } label: {
                        Label("Zavod sozlamalariga qaytarish", systemImage: "exclamationmark.arrow.triangle.2.circlepath")
                    }
                    Button(role: .destructive) { pending = .unbind } label: {
                        Label("Soatni ilovadan ajratish", systemImage: "link.badge.plus")
                    }
                }
                .disabled(!store.isReady)
            }
            .navigationTitle("Soat")
            .confirmationDialog(title(for: pending), isPresented: Binding(get: { pending != nil },
                                                                           set: { if !$0 { pending = nil } }),
                                titleVisibility: .visible) {
                Button(confirmLabel(for: pending), role: .destructive) { perform(pending) }
                Button("Bekor qilish", role: .cancel) { pending = nil }
            }
        }
    }

    private func link<Destination: View>(_ title: String, _ icon: String, _ color: Color,
                                         @ViewBuilder destination: @escaping () -> Destination) -> some View {
        NavigationLink {
            destination()
        } label: {
            Label {
                Text(title)
            } icon: {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 29, height: 29)
                    .background(color.gradient, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            }
        }
    }

    private func title(for p: Pending?) -> String {
        switch p {
        case .reboot: return "Soat qayta yuklansinmi?"
        case .powerOff: return "Soat o'chirilsinmi? Qayta yoqish uchun tugmani bosib turing."
        case .reset: return "Soatdagi barcha ma'lumotlar o'chadi. Davom etamizmi?"
        case .unbind: return "Soat ilovadan ajratilsinmi? Keyin qayta bog'lash kerak bo'ladi."
        case .none: return ""
        }
    }

    private func confirmLabel(for p: Pending?) -> String {
        switch p {
        case .reboot: return "Qayta yuklash"
        case .powerOff: return "O'chirish"
        case .reset: return "Zavod sozlamalariga qaytarish"
        case .unbind: return "Ajratish"
        case .none: return "OK"
        }
    }

    private func perform(_ p: Pending?) {
        pending = nil
        switch p {
        case .reboot: FCBridge.reboot(completion: store.done("Soat qayta yuklanmoqda"))
        case .powerOff: FCBridge.powerOff(completion: store.done("Soat o'chirilmoqda"))
        case .reset: FCBridge.factoryReset(completion: store.done("Soat zavod sozlamalariga qaytarildi"))
        case .unbind: store.unbind()
        case .none: break
        }
    }
}
