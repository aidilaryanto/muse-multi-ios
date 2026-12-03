import SwiftUI
import UserNotifications

@main
struct MuseMultiApp: App {
    @StateObject private var state = AppState()
    @Environment(\.scenePhase) private var scenePhase
    private let notificationDelegate = MuseNotificationDelegate()

    init() {
        UNUserNotificationCenter.current().delegate = notificationDelegate
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(state)
                .onChange(of: scenePhase) { _, phase in
                    switch phase {
                    case .background:
                        state.flushSessionDuration()
                        state.webViewManager.flushAllCookies()
                        state.webViewManager.pauseAllWebViews()
                    case .active:
                        if let id = state.activeAccountId {
                            state.webViewManager.resumeActiveWebView(id)
                        } else {
                            state.refreshTelemetry(probeNetwork: false, checkCookies: true)
                        }
                    default:
                        break
                    }
                }
        }
    }
}

struct ContentView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        ZStack {
            if let account = state.activeAccount {
                WebViewWorkspaceView(account: account)
                    .environmentObject(state)
                    .id("\(account.id)-\(state.renderEpoch)")
                    .ignoresSafeArea()
            } else {
                HomeView()
                    .environmentObject(state)
            }
            if let toast = state.toastMessage {
                VStack {
                    Spacer()
                    Text(toast)
                        .font(MuseFont.bodySmall())
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(Color.black.opacity(0.85))
                        .clipShape(Capsule())
                        .padding(.bottom, 96)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .animation(.easeInOut(duration: 0.2), value: state.toastMessage)
            }
        }
    }
}
