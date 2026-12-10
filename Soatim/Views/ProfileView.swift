import SwiftUI

struct ProfileView: View {
    @EnvironmentObject var store: WatchStore
    @EnvironmentObject var db: HealthDB

    @AppStorage("profileMale") private var male = true
    @AppStorage("profileAge") private var age = 30
    @AppStorage("profileHeight") private var height = 175
    @AppStorage("profileWeight") private var weight = 72
    @AppStorage("goalSteps") private var goalSteps = 8000
    @AppStorage("goalKcal") private var goalKcal = 400
    @AppStorage("goalMinutes") private var goalMinutes = 30
    @State private var confirmClear = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Jins", selection: $male) {
                        Text("Erkak").tag(true)
                        Text("Ayol").tag(false)
                    }
                    .pickerStyle(.segmented)
                    Stepper("Yosh: \(age)", value: $age, in: 5...100)
                    Stepper("Bo'y: \(height) sm", value: $height, in: 100...230)
                    Stepper("Vazn: \(weight) kg", value: $weight, in: 25...250)
                    Button {
                        FCBridge.setProfile(male: male, age: age, heightCm: Double(height), weightKg: Double(weight),
                                            completion: store.done("Profil soatga yuborildi"))
                    } label: {
                        Label("Soatga yuborish", systemImage: "paperplane.fill")
                    }
                    .disabled(!store.isReady)
                } header: {
                    Text("Shaxsiy ma'lumotlar")
                } footer: {
                    Text("Soat kaloriya va masofani shu ma'lumotlar asosida hisoblaydi.")
                }

                Section("Kunlik maqsad") {
                    Stepper("Qadamlar: \(Fmt.number(Double(goalSteps)))", value: $goalSteps, in: 1000...50000, step: 500)
                    Stepper("Kaloriya: \(goalKcal) kkal", value: $goalKcal, in: 50...3000, step: 50)
                    Stepper("Faol vaqt: \(goalMinutes) daq", value: $goalMinutes, in: 5...300, step: 5)
                    Button {
                        FCBridge.setGoal(steps: goalSteps,
                                         distanceMeters: Int(Double(goalSteps) * Double(height) * 0.0041),
                                         kcal: goalKcal, minutes: goalMinutes,
                                         completion: store.done("Maqsad soatga yuborildi"))
                    } label: {
                        Label("Maqsadni soatga yuborish", systemImage: "target")
                    }
                    .disabled(!store.isReady)
                }

                Section {
                    LabeledContent("Saqlangan yozuvlar", value: Fmt.number(Double(db.samples.count)))
                    LabeledContent("Oxirgi sinxronlash", value: Fmt.relative(db.lastSync))
                    ShareLink(item: db.csvExport(), preview: SharePreview("Soatim ma'lumotlari (CSV)")) {
                        Label("Ma'lumotlarni eksport qilish (CSV)", systemImage: "square.and.arrow.up")
                    }
                    Button(role: .destructive) {
                        confirmClear = true
                    } label: {
                        Label("Telefondagi tarixni o'chirish", systemImage: "trash")
                    }
                } header: {
                    Text("Ma'lumotlar")
                } footer: {
                    Text("Barcha sog'liq ma'lumotlari faqat shu iPhone'da saqlanadi va hech qayerga yuborilmaydi.")
                }

                Section("Ilova haqida") {
                    LabeledContent("Ilova", value: "Soatim \(appVersion)")
                    LabeledContent("FitCloudKit SDK", value: FCBridge.sdkVersion())
                    NavigationLink {
                        LogView()
                    } label: {
                        Label("Aloqa jurnali", systemImage: "list.bullet.rectangle")
                    }
                }
            }
            .navigationTitle("Profil")
            .confirmationDialog("Telefondagi barcha tarix o'chirilsinmi? Soatdagi ma'lumotlarga ta'sir qilmaydi.",
                                isPresented: $confirmClear, titleVisibility: .visible) {
                Button("O'chirish", role: .destructive) { db.clearAll() }
                Button("Bekor qilish", role: .cancel) {}
            }
        }
    }

    private var appVersion: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(v) (\(b))"
    }
}
