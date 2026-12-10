import Combine
import Foundation
import SwiftUI
import UIKit

/// Qidiruvda topilgan soat.
struct ScannedDevice: Identifiable, Hashable {
    let id: String          // CBPeripheral UUID
    var name: String
    var rssi: Int
    var mac: String
    var chip: String
    var project: String
    var paired: Bool
}

struct LogLine: Identifiable, Hashable {
    let id = UUID()
    let time: Date
    let text: String
    let isError: Bool
}

struct RealtimeReading: Identifiable, Hashable {
    let id = UUID()
    let time: Date
    let hr: Int
    let spo2: Int
    let sys: Int
    let dia: Int
}

enum WatchPhase: Equatable {
    case noDevice        // hali bog'langan soat yo'q
    case scanning
    case connecting
    case binding         // soat ekranida tasdiqlash kutilmoqda
    case connected       // ulandi, tayyorlanmoqda
    case ready           // to'liq ishlashga tayyor
    case disconnected    // bog'langan, lekin hozir ulanmagan

    var title: String {
        switch self {
        case .noDevice: return "Soat bog'lanmagan"
        case .scanning: return "Qidirilmoqda…"
        case .connecting: return "Ulanmoqda…"
        case .binding: return "Bog'lanmoqda…"
        case .connected: return "Tayyorlanmoqda…"
        case .ready: return "Ulangan"
        case .disconnected: return "Uzilgan"
        }
    }
}

/// Ilovaning markaziy holati: soat bilan barcha aloqa shu yerda.
@MainActor
final class WatchStore: ObservableObject {
    static let shared = WatchStore()

    // Holat
    @Published var phase: WatchPhase = .noDevice
    @Published var bluetoothOn = true
    @Published var devices: [ScannedDevice] = []
    @Published var deviceName: String = "Hoco Y40"
    @Published var battery: Int?
    @Published var charging = false
    @Published var today: [String: Double] = [:]
    @Published var latest: [String: Double] = [:]
    @Published var syncing = false
    @Published var syncProgress: Double = 0
    @Published var banner: String?
    @Published var needsForceBind = false
    @Published var logs: [LogLine] = []
    @Published var realtime: [RealtimeReading] = []
    @Published var findingWatch = false
    @Published var cameraRequested = false
    @Published var photoTrigger = 0     // soatdan «suratga ol» buyrug'i soni
    @Published var configVersion = 0   // sozlamalar ekranlarini yangilash uchun

    let db = HealthDB()
    private var pairingInProgress = false
    private var bannerTask: Task<Void, Never>?
    private var eventSubscription: AnyCancellable?
    private var liveSubscription: AnyCancellable?

    // Doimiy sozlamalar (UserDefaults)
    private let defaults = UserDefaults.standard

    var userId: String {
        if let id = defaults.string(forKey: "userId"), !id.isEmpty {
            return id
        }
        let id = String(Int.random(in: 100_000...999_999))
        defaults.set(id, forKey: "userId")
        return id
    }

    /// Soat tili (FITCLOUDLANGUAGE kodi), -1 — tanlanmagan.
    var preferredLanguage: Int {
        get { defaults.object(forKey: "preferredLanguage") as? Int ?? -1 }
        set { defaults.set(newValue, forKey: "preferredLanguage"); objectWillChange.send() }
    }

    /// Ulanganda ob-havoni avtomatik yuborish.
    var autoWeather: Bool {
        get { defaults.object(forKey: "autoWeather") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "autoWeather"); objectWillChange.send() }
    }

    var isReady: Bool { phase == .ready }

    private init() {}

    // MARK: - Ishga tushirish

    func start() {
        guard eventSubscription == nil else { return }
        // FCBridge hodisalarni har doim asosiy oqimda e'lon qiladi.
        eventSubscription = NotificationCenter.default
            .publisher(for: Notification.Name("FCBridgeEvent"))
            .receive(on: DispatchQueue.main)
            .sink { [weak self] note in
                self?.handle(note.userInfo ?? [:])
            }
        // Har qanday holat o'zgarishidan so'ng Dynamic Island yangilanadi (0.5 s kechikish bilan).
        liveSubscription = objectWillChange
            .merge(with: FindPhoneService.shared.objectWillChange)
            .debounce(for: .milliseconds(500), scheduler: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.refreshLiveActivity()
            }
        FCBridge.start()
        bluetoothOn = FCBridge.isBluetoothPoweredOn()
        if let last = FCBridge.lastDevice(), (last["unbound"] as? Bool) != true {
            deviceName = (last["name"] as? String) ?? deviceName
            phase = FCBridge.isReady() ? .ready : (FCBridge.isConnected() ? .connected : .disconnected)
            if phase == .ready { onReady() }
        }
        FindPhoneService.shared.requestNotificationPermission()
    }

    // MARK: - Hodisalar

    private func handle(_ info: [AnyHashable: Any]) {
        guard let event = info["event"] as? String else { return }
        let error = info["error"] as? String
        let result = (info["result"] as? NSNumber)?.boolValue

        switch event {
        case "bluetoothState":
            bluetoothOn = FCBridge.isBluetoothPoweredOn()
        case "discovered":
            if let d = info["device"] as? [String: Any] { upsertDevice(d) }
        case "scanStopped":
            if phase == .scanning { phase = FCBridge.isBound() ? .disconnected : .noDevice }
        case "scanError":
            show("Qidirishda xato: \(error ?? "noma'lum")")
            if phase == .scanning { phase = .noDevice }
        case "connecting":
            phase = .connecting
        case "connected":
            if phase != .ready { phase = .connected }
            log("Soatga ulandi")
        case "connectFailed":
            phase = FCBridge.isBound() ? .disconnected : .noDevice
            pairingInProgress = false
            show("Ulanib bo'lmadi: \(error ?? "soatni telefonga yaqinlashtiring")")
        case "disconnected":
            phase = FCBridge.isBound() ? .disconnected : .noDevice
            battery = nil
            log("Soat uzildi\(error.map { ": \($0)" } ?? "")")
        case "writeReady":
            if pairingInProgress {
                FCBridge.bindUser(userId, force: false, completion: nil)
            }
        case "bindBegin":
            phase = .binding
            show("Soat ekranida bog'lanishni tasdiqlang")
        case "bindResult":
            if result == false {
                log("Bog'lash muvaffaqiyatsiz: \(error ?? "-")", isError: true)
            }
        case "initResult":
            if result == true {
                pairingInProgress = false
                needsForceBind = false
                if phase != .ready { phase = .connected }
            } else {
                let code = (info["code"] as? NSNumber)?.intValue ?? 0
                if code == 30001 {
                    needsForceBind = true
                    show("Soat boshqa ilovaga (FitCloudPro) bog'langan. «Majburan bog'lash»ni bosing.")
                } else {
                    show("Bog'lash yakunlanmadi: \(error ?? "qayta urinib ko'ring")")
                }
                phase = .connected
            }
        case "loginResult":
            if result == false { log("Kirish xatosi: \(error ?? "-")", isError: true) }
        case "preparing":
            if phase != .ready { phase = .connected }
        case "ready":
            phase = .ready
            onReady()
        case "battery":
            battery = (info["percent"] as? NSNumber)?.intValue
            charging = (info["charging"] as? NSNumber)?.boolValue ?? false
        case "lowBattery":
            show("Soat batareyasi kam qoldi")
        case "kickedOut":
            phase = .noDevice
            show("Soat boshqa telefon yoki ilovaga bog'landi")
        case "pairingMismatch":
            show("Bluetooth juftligi buzilgan. iPhone Sozlamalar → Bluetooth'da soatni «Unutish» qilib, qayta bog'lang.")
        case "rebootRecommended":
            show("Soatni qayta ishga tushirish tavsiya etiladi")
        case "findPhone":
            FindPhoneService.shared.start()
        case "stopFindPhone":
            FindPhoneService.shared.stop(notifyWatch: false)
        case "findWatchStopped":
            findingWatch = false
        case "takePhoto":
            if cameraRequested {
                photoTrigger += 1
            } else {
                cameraRequested = true
            }
        case "openCamera":
            cameraRequested = true
        case "closeCamera":
            cameraRequested = false
        case "realtime":
            if let records = info["records"] as? [[String: Any]] {
                for r in records {
                    let reading = RealtimeReading(
                        time: (r["time"] as? Date) ?? Date(),
                        hr: (r["hr"] as? NSNumber)?.intValue ?? 0,
                        spo2: (r["spo2"] as? NSNumber)?.intValue ?? 0,
                        sys: (r["sys"] as? NSNumber)?.intValue ?? 0,
                        dia: (r["dia"] as? NSNumber)?.intValue ?? 0)
                    realtime.append(reading)
                }
                if realtime.count > 300 { realtime.removeFirst(realtime.count - 300) }
            }
        case "watchMeasured", "workoutEnded":
            Task { [weak self] in
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                self?.syncNow(silent: true)
            }
        case "alarmsChanged", "configChanged", "watchfaceChanged":
            configVersion += 1
        case "sos":
            show("Soatdan SOS signali keldi!")
        case "log":
            if let message = info["message"] as? String {
                let level = (info["level"] as? NSNumber)?.intValue ?? 2
                log(message, isError: level >= 4)
            }
        default:
            break
        }
    }

    private func upsertDevice(_ d: [String: Any]) {
        let device = ScannedDevice(
            id: (d["uuid"] as? String) ?? UUID().uuidString,
            name: (d["name"] as? String) ?? "Soat",
            rssi: (d["rssi"] as? NSNumber)?.intValue ?? 0,
            mac: (d["mac"] as? String) ?? "",
            chip: (d["chip"] as? String) ?? "",
            project: (d["project"] as? String) ?? "",
            paired: (d["paired"] as? NSNumber)?.boolValue ?? false)
        if let i = devices.firstIndex(where: { $0.id == device.id }) {
            devices[i] = device
        } else {
            devices.append(device)
        }
        devices.sort { $0.rssi > $1.rssi }
    }

    /// Soat tayyor bo'lganda bajariladigan ishlar.
    private func onReady() {
        if let last = FCBridge.lastDevice() {
            deviceName = (last["name"] as? String) ?? deviceName
        }
        refreshBattery()
        refreshToday()
        refreshLatest()
        if preferredLanguage >= 0 {
            FCBridge.setLanguage(preferredLanguage, completion: nil)
        }
        if autoWeather {
            WeatherService.shared.updateAndSend(silent: true)
        }
        let stale = db.lastSync.map { Date().timeIntervalSince($0) > 30 * 60 } ?? true
        if stale {
            syncNow(silent: true)
        }
        configVersion += 1
    }

    // MARK: - Amallar

    func startScan() {
        guard FCBridge.isBluetoothPoweredOn() else {
            FCBridge.showBluetoothPowerAlert()
            show("Bluetooth'ni yoqing")
            return
        }
        devices = []
        phase = .scanning
        FCBridge.startScan()
    }

    func stopScan() {
        FCBridge.stopScan()
        if phase == .scanning { phase = FCBridge.isBound() ? .disconnected : .noDevice }
    }

    func connect(_ device: ScannedDevice) {
        FCBridge.stopScan()
        pairingInProgress = true
        needsForceBind = false
        deviceName = device.name
        phase = .connecting
        if !FCBridge.connectDevice(uuid: device.id) {
            pairingInProgress = false
            phase = .noDevice
            show("Qurilma ro'yxatdan topilmadi, qayta qidiring")
        }
    }

    func forceBind() {
        needsForceBind = false
        pairingInProgress = true
        phase = .binding
        FCBridge.bindUser(userId, force: true) { [weak self] ok, error in
            if !ok { self?.show("Majburan bog'lash bo'lmadi: \(error?.localizedDescription ?? "-")") }
        }
    }

    func cancelPairing() {
        pairingInProgress = false
        needsForceBind = false
        FCBridge.ignoreConnectedDevice()
        phase = .noDevice
    }

    func reconnect() {
        if FCBridge.reconnectLastDevice() {
            phase = .connecting
        } else {
            show("Oldin bog'langan soat yo'q. Qidiruvdan soatni tanlang.")
        }
    }

    func unbind() {
        FCBridge.unbind { [weak self] ok, error in
            guard let self else { return }
            if ok {
                self.phase = .noDevice
                self.battery = nil
                self.show("Soat ilovadan ajratildi")
            } else {
                self.show("Ajratib bo'lmadi: \(error?.localizedDescription ?? "-")")
            }
        }
    }

    func refreshBattery() {
        FCBridge.fetchBattery { [weak self] ok, percent, charging in
            guard ok else { return }
            self?.battery = percent
            self?.charging = charging
        }
    }

    func refreshToday() {
        FCBridge.fetchToday { [weak self] ok, data in
            guard ok, let data else { return }
            self?.today = data.mapValues { $0.doubleValue }
        }
    }

    func refreshLatest() {
        FCBridge.fetchLatestMeasurements { [weak self] ok, data in
            guard ok, let data else { return }
            self?.latest = data.mapValues { $0.doubleValue }
        }
    }

    func syncNow(silent: Bool = false) {
        guard isReady, !syncing else {
            if !silent { show("Soat ulanmagan") }
            return
        }
        syncing = true
        syncProgress = 0
        FCBridge.syncHistory(progress: { [weak self] p in
            self?.syncProgress = Double(p)
        }, completion: { [weak self] ok, items, error in
            guard let self else { return }
            self.syncing = false
            let samples: [HealthSample] = items.compactMap { d in
                guard let kind = d["kind"] as? String,
                      let time = d["time"] as? Date,
                      let value = (d["value"] as? NSNumber)?.doubleValue else { return nil }
                var extra: [String: Double] = [:]
                for key in ["steps", "meters", "kcal", "avgHR"] {
                    if let n = d[key] as? NSNumber { extra[key] = n.doubleValue }
                }
                return HealthSample(kind: kind, time: time, value: value,
                                    value2: (d["value2"] as? NSNumber)?.doubleValue,
                                    extra: extra.isEmpty ? nil : extra)
            }
            let added = self.db.merge(samples)
            self.refreshToday()
            self.refreshLatest()
            if !silent {
                if ok {
                    self.show(added > 0 ? "Sinxronlandi: \(added) ta yangi yozuv" : "Yangi ma'lumot yo'q")
                } else {
                    self.show("Sinxronlash xatosi: \(error?.localizedDescription ?? "-")")
                }
            }
        })
    }

    func findWatch() {
        findingWatch = true
        FCBridge.findWatch { [weak self] ok, _ in
            if !ok {
                self?.findingWatch = false
                self?.show("Soatni topish buyrug'i yuborilmadi")
            }
        }
    }

    func stopFindWatch() {
        findingWatch = false
        FCBridge.stopFindWatch(completion: nil)
    }

    // MARK: - Dynamic Island

    /// Joriy holatni Dynamic Island / qulflangan ekranga chiqaradi.
    func refreshLiveActivity() {
        if phase == .noDevice {
            LiveActivityManager.shared.endIfNeeded()
            return
        }
        let measuringNow = (realtime.last.map { Date().timeIntervalSince($0.time) < 10 }) ?? false
        let mode: String
        let detail: String
        if FindPhoneService.shared.ringing {
            mode = "find"; detail = "Telefon qidirilmoqda!"
        } else if findingWatch {
            mode = "findWatch"; detail = "Soat jiringlamoqda"
        } else if syncing {
            mode = "sync"; detail = "Sinxronlash \(Int(syncProgress * 100))%"
        } else if measuringNow {
            mode = "measure"; detail = "Puls o'lchanmoqda"
        } else if isReady {
            mode = "idle"; detail = "Ulangan"
        } else {
            mode = "offline"; detail = phase.title
        }
        let heartRate = realtime.last(where: { $0.hr > 0 })?.hr
            ?? Int(latest["hr"] ?? 0)
        let goal = UserDefaults.standard.object(forKey: "goalSteps") as? Int ?? 8000
        let state = WatchActivityAttributes.ContentState(
            connected: isReady,
            battery: battery ?? -1,
            charging: charging,
            steps: Int(today["steps"] ?? 0),
            stepGoal: goal,
            heartRate: heartRate,
            mode: mode,
            detail: detail)
        LiveActivityManager.shared.show(name: deviceName, state: state)
    }

    // MARK: - Xabarlar va jurnal

    func show(_ text: String) {
        banner = text
        log(text)
        bannerTask?.cancel()
        bannerTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            if !Task.isCancelled { self?.banner = nil }
        }
    }

    func log(_ text: String, isError: Bool = false) {
        logs.append(LogLine(time: Date(), text: text, isError: isError))
        if logs.count > 800 { logs.removeFirst(logs.count - 800) }
    }

    /// Natijani foydalanuvchiga ko'rsatadigan umumiy yakun bloki.
    nonisolated func done(_ success: String) -> (Bool, Error?) -> Void {
        return { ok, error in
            let text = ok ? success : "Xato: \(error?.localizedDescription ?? "soat javob bermadi")"
            Task { @MainActor in
                WatchStore.shared.show(text)
                if ok { WatchStore.shared.configVersion += 1 }
            }
        }
    }
}
