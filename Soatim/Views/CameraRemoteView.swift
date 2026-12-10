import SwiftUI
import UIKit

/// Soatdan masofadan boshqariladigan kamera: soatda «surat» bosilsa, iPhone suratga oladi.
struct CameraRemoteView: View {
    @EnvironmentObject var store: WatchStore
    @Environment(\.dismiss) private var dismiss
    @State private var savedCount = 0

    var body: some View {
        ZStack(alignment: .top) {
            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                CameraPicker(trigger: store.photoTrigger) {
                    savedCount += 1
                }
                .ignoresSafeArea()
            } else {
                Color.black.ignoresSafeArea()
                Text("Kamera mavjud emas").foregroundStyle(.white)
            }
            HStack {
                Label("Soatdagi tugma bilan suratga oling", systemImage: "applewatch")
                    .font(.footnote.weight(.semibold))
                Spacer()
                if savedCount > 0 {
                    Text("\(savedCount) ta saqlandi").font(.footnote)
                }
                Button("Yopish") { dismiss() }
                    .font(.footnote.bold())
            }
            .padding(12)
            .background(.ultraThinMaterial, in: Capsule())
            .padding()

            VStack {
                Spacer()
                Button {
                    store.photoTrigger += 1
                } label: {
                    Circle()
                        .strokeBorder(.white, lineWidth: 4)
                        .background(Circle().fill(.white.opacity(0.85)).padding(6))
                        .frame(width: 76, height: 76)
                }
                .padding(.bottom, 36)
            }
        }
        .onAppear { FCBridge.notifyCamera(open: true) }
        .onDisappear {
            FCBridge.notifyCamera(open: false)
            store.cameraRequested = false
        }
    }
}

private struct CameraPicker: UIViewControllerRepresentable {
    let trigger: Int
    let onSaved: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onSaved: onSaved) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.cameraCaptureMode = .photo
        picker.showsCameraControls = false   // o'z tugmamiz; takePicture() darhol saqlaydi
        picker.delegate = context.coordinator
        context.coordinator.lastTrigger = trigger
        return picker
    }

    func updateUIViewController(_ picker: UIImagePickerController, context: Context) {
        if trigger != context.coordinator.lastTrigger {
            context.coordinator.lastTrigger = trigger
            picker.takePicture()
        }
    }

    @MainActor
    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        var lastTrigger = 0
        let onSaved: () -> Void

        init(onSaved: @escaping () -> Void) {
            self.onSaved = onSaved
        }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage {
                UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
                onSaved()
            }
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            // Foydalanuvchi o'zi yopadi — hech narsa qilmaymiz.
        }
    }
}
