import AudioToolbox
import Foundation
import UIKit
import UserNotifications

/// Soatdan «Telefonni topish» buyrug'i kelganda telefonni jiringlatadi.
@MainActor
final class FindPhoneService: ObservableObject {
    static let shared = FindPhoneService()

    @Published private(set) var ringing = false
    private var timer: Timer?
    private var ticks = 0

    private init() {}

    func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    func start() {
        guard !ringing else { return }
        ringing = true
        ticks = 0
        if UIApplication.shared.applicationState != .active {
            postLocalNotification()
        }
        timer = Timer.scheduledTimer(withTimeInterval: 1.2, repeats: true) { _ in
            Task { @MainActor in
                FindPhoneService.shared.tick()
            }
        }
        tick()
    }

    private func tick() {
        guard ringing else { return }
        ticks += 1
        AudioServicesPlaySystemSound(1005)               // signal ovozi
        AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
        if ticks >= 50 {                                 // ~1 daqiqadan so'ng o'zi to'xtaydi
            stop(notifyWatch: true)
        }
    }

    func stop(notifyWatch: Bool) {
        guard ringing else { return }
        ringing = false
        timer?.invalidate()
        timer = nil
        if notifyWatch {
            FCBridge.notifyFindPhoneRingEnded()
        }
    }

    private func postLocalNotification() {
        let content = UNMutableNotificationContent()
        content.title = "Telefoningiz shu yerda!"
        content.body = "Soatdan telefonni topish buyrug'i keldi."
        content.sound = .default
        let request = UNNotificationRequest(identifier: "findPhone", content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }
}
