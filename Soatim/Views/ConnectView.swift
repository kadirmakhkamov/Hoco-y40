import SwiftUI

/// Soatni qidirish va ilovaga bog'lash ekrani.
struct ConnectView: View {
    @EnvironmentObject var store: WatchStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                statusSection

                if store.needsForceBind {
                    Section {
                        VStack(alignment: .leading, spacing: 10) {
                            Label("Soat boshqa ilovaga bog'langan", systemImage: "link.badge.plus")
                                .font(.headline)
                            Text("Soat hali FitCloudPro (yoki boshqa telefon) bilan bog'langan. «Majburan bog'lash» eski bog'lanishni bekor qilib, soatni Soatim'ga o'tkazadi. Soat ekranida tasdiqlash so'ralsa, ✓ ni bosing.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                            Button {
                                store.forceBind()
                            } label: {
                                Label("Majburan bog'lash", systemImage: "bolt.fill")
                                    .frame(maxWidth: .infinity)
                            }
                            .primaryAction()
                        }
                        .padding(.vertical, 4)
                    }
                }

                if store.phase == .scanning || !store.devices.isEmpty {
                    Section {
                        if store.devices.isEmpty {
                            HStack {
                                ProgressView()
                                Text("Atrofdagi soatlar qidirilmoqda…")
                                    .foregroundStyle(.secondary)
                            }
                        }
                        ForEach(store.devices) { device in
                            Button {
                                store.connect(device)
                            } label: {
                                DeviceRow(device: device)
                            }
                            .disabled(store.phase == .connecting || store.phase == .binding)
                        }
                    } header: {
                        Text("Topilgan qurilmalar")
                    } footer: {
                        Text("Hoco Y40 odatda «Y40» yoki shunga o'xshash nom bilan ko'rinadi. Eng yaqin (signali kuchli) qurilma yuqorida.")
                    }
                }

                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        step(1, "FitCloudPro ilovasida: Qurilma → «Ajratish / Unbind». (Ilovani o'chirmasdan oldin.)")
                        step(2, "iPhone Sozlamalar → Bluetooth → soat yonidagi (i) → «Ushbu qurilmani unutish».")
                        step(3, "Soatni telefonga yaqin qo'yib, pastdagi «Qidirish»ni bosing.")
                        step(4, "Ro'yxatdan soatni tanlang va soat ekranida tasdiqlang.")
                        step(5, "Bluetooth juftlash so'rovi chiqsa — «Juftlash»ni bosing (bildirishnomalar uchun shart).")
                    }
                    .padding(.vertical, 4)
                } header: {
                    Text("Bog'lash tartibi")
                }
            }
            .navigationTitle("Soatni ulash")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Yopish") {
                        if store.phase == .scanning { store.stopScan() }
                        dismiss()
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                bottomButton
            }
            .onChange(of: store.phase) { phase in
                if phase == .ready {
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 1_200_000_000)
                        dismiss()
                    }
                }
            }
        }
    }

    private var statusSection: some View {
        Section {
            HStack(spacing: 14) {
                ZStack {
                    Circle().fill(statusColor.opacity(0.15)).frame(width: 52, height: 52)
                    Image(systemName: statusIcon)
                        .font(.title2)
                        .foregroundStyle(statusColor)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(store.phase.title).font(.headline)
                    Text(statusDetail)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if [.connecting, .binding, .connected].contains(store.phase) {
                    ProgressView()
                }
            }
            .padding(.vertical, 4)
            if !store.bluetoothOn {
                Label("Bluetooth o'chiq. Boshqaruv markazidan yoqing.", systemImage: "antenna.radiowaves.left.and.right.slash")
                    .foregroundStyle(.red)
                    .font(.footnote)
            }
        }
    }

    private var bottomButton: some View {
        Group {
            if store.phase == .scanning {
                Button {
                    store.stopScan()
                } label: {
                    Label("Qidirishni to'xtatish", systemImage: "stop.circle")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .secondaryAction()
            } else if store.phase == .disconnected {
                HStack {
                    Button {
                        store.reconnect()
                    } label: {
                        Label("Qayta ulanish", systemImage: "arrow.clockwise")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .primaryAction()
                    Button {
                        store.startScan()
                    } label: {
                        Label("Qidirish", systemImage: "magnifyingglass")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .secondaryAction()
                }
            } else if store.phase != .ready {
                Button {
                    store.startScan()
                } label: {
                    Label("Qidirish", systemImage: "magnifyingglass")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .primaryAction()
                .disabled(store.phase == .connecting || store.phase == .binding)
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
        .background(.bar)
    }

    private func step(_ n: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(n)")
                .font(.caption.bold())
                .frame(width: 22, height: 22)
                .background(Color.brand.opacity(0.15), in: Circle())
                .foregroundStyle(Color.brand)
            Text(text).font(.footnote)
        }
    }

    private var statusIcon: String {
        switch store.phase {
        case .ready: return "checkmark.circle.fill"
        case .binding: return "hand.tap.fill"
        case .scanning: return "dot.radiowaves.left.and.right"
        case .disconnected: return "bolt.horizontal.circle"
        default: return "applewatch"
        }
    }

    private var statusColor: Color {
        switch store.phase {
        case .ready: return .green
        case .disconnected: return .orange
        case .noDevice: return .secondary
        default: return .brand
        }
    }

    private var statusDetail: String {
        switch store.phase {
        case .noDevice: return "Soatni topish uchun «Qidirish»ni bosing"
        case .scanning: return "\(store.devices.count) ta qurilma topildi"
        case .connecting: return "\(store.deviceName) bilan aloqa o'rnatilmoqda"
        case .binding: return "Soat ekranida ✓ belgisini bosing"
        case .connected: return "Sozlamalar o'qilmoqda…"
        case .ready: return "\(store.deviceName) tayyor"
        case .disconnected: return "\(store.deviceName) yaqin atrofda emas yoki Bluetooth o'chiq"
        }
    }
}

struct DeviceRow: View {
    let device: ScannedDevice

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "applewatch.watchface")
                .font(.title2)
                .foregroundStyle(Color.brand)
                .frame(width: 36)
            VStack(alignment: .leading, spacing: 3) {
                Text(device.name)
                    .font(.body.weight(.medium))
                    .foregroundStyle(.primary)
                Text([device.mac, device.chip].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            SignalBars(rssi: device.rssi)
        }
        .padding(.vertical, 2)
    }
}

struct SignalBars: View {
    let rssi: Int

    private var level: Int {
        switch rssi {
        case (-60)...0: return 4
        case (-70)..<(-60): return 3
        case (-80)..<(-70): return 2
        default: return 1
        }
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: 2) {
            ForEach(1...4, id: \.self) { i in
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(i <= level ? Color.brand : Color.secondary.opacity(0.25))
                    .frame(width: 4, height: CGFloat(4 + i * 3))
            }
        }
    }
}
