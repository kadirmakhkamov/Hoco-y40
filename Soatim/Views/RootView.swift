import SwiftUI

struct RootView: View {
    @EnvironmentObject var store: WatchStore
    @EnvironmentObject var findPhone: FindPhoneService
    @State private var showConnect = false

    var body: some View {
        TabView {
            DashboardView(showConnect: $showConnect)
                .tabItem { Label("Bugun", systemImage: "heart.text.square") }
            HistoryView()
                .tabItem { Label("Tarix", systemImage: "chart.bar.xaxis") }
            WatchSettingsView(showConnect: $showConnect)
                .tabItem { Label("Soat", systemImage: "applewatch") }
            ProfileView()
                .tabItem { Label("Profil", systemImage: "person.crop.circle") }
        }
        .overlay(alignment: .top) {
            if let text = store.banner {
                BannerView(text: text)
                    .padding(.top, 6)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .onTapGesture { store.banner = nil }
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: store.banner)
        .sheet(isPresented: $showConnect) {
            ConnectView()
                .environmentObject(store)
        }
        .fullScreenCover(isPresented: Binding(get: { findPhone.ringing },
                                              set: { if !$0 { findPhone.stop(notifyWatch: true) } })) {
            FindPhoneOverlay()
        }
        .sheet(isPresented: $store.cameraRequested) {
            CameraRemoteView()
        }
        .onAppear {
            if store.phase == .noDevice && !FCBridge.isBound() {
                showConnect = true
            }
        }
    }
}

/// Soatdan «telefonni top» kelganda to'liq ekran.
struct FindPhoneOverlay: View {
    @EnvironmentObject var findPhone: FindPhoneService

    var body: some View {
        VStack(spacing: 28) {
            Spacer()
            Image(systemName: "iphone.radiowaves.left.and.right")
                .font(.system(size: 90))
                .foregroundStyle(.white)
                .symbolEffectPulse()
            Text("Telefoningiz shu yerda!")
                .font(.largeTitle.bold())
                .foregroundStyle(.white)
            Text("Soatdan qidiruv buyrug'i keldi")
                .foregroundStyle(.white.opacity(0.8))
            Spacer()
            Button {
                findPhone.stop(notifyWatch: true)
            } label: {
                Text("Topdim")
                    .font(.title3.bold())
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(.white, in: RoundedRectangle(cornerRadius: 16))
                    .foregroundStyle(Color.brand)
            }
            .padding(.horizontal, 32)
            .padding(.bottom, 40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.brand.gradient)
    }
}

extension View {
    /// iOS 17+ da pulsatsiya effekti, iOS 16 da oddiy ko'rinish.
    @ViewBuilder
    func symbolEffectPulse() -> some View {
        if #available(iOS 17.0, *) {
            self.symbolEffect(.pulse)
        } else {
            self
        }
    }
}
