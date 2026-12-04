import SwiftUI
import WebKit

struct WebViewWorkspaceView: View {
    @EnvironmentObject private var state: AppState
    var account: MuseAccount

    @State private var loadProgress = 0
    @State private var quickBarExpanded = false
    @State private var xFraction: CGFloat = 1
    @State private var yFraction: CGFloat = 0.02
    @State private var pillSize: CGSize = .zero

    private static let xKey = "muse_floating_x_fraction"
    private static let yKey = "muse_floating_y_fraction"

    var body: some View {
        ZStack(alignment: .top) {
            MuseColors.obsidianBg.ignoresSafeArea()
            MuseWebViewContainer(account: account) { progress in
                loadProgress = progress
            }
            .ignoresSafeArea()
            if loadProgress > 0 && loadProgress < 100 {
                GeometryReader { proxy in
                    Rectangle()
                        .fill(MuseColors.mintPrimary)
                        .frame(width: proxy.size.width * CGFloat(loadProgress) / 100, height: 2)
                }
                .frame(height: 2)
            }
            GeometryReader { proxy in
                let maxOffsetX = max(0, proxy.size.width - pillSize.width)
                let maxOffsetY = max(0, proxy.size.height - pillSize.height)
                let offsetX = xFraction * maxOffsetX
                let offsetY = yFraction * maxOffsetY
                ZStack {
                    if quickBarExpanded {
                        ExpandedQuickBar(
                            account: account,
                            onBack: { goBackOrHome() },
                            onSwitchAccount: { next in
                                quickBarExpanded = false
                                state.openAccount(next)
                            },
                            onSyncUsage: { syncUsage() },
                            onWebAction: { testId in
                                state.webViewManager.triggerWebAction(accountId: account.id, testId: testId)
                            },
                            onReload: { state.webViewManager.webView(for: account.id)?.reload() },
                            onCollapse: { quickBarExpanded = false },
                            onDrag: { delta in movePill(by: delta, in: proxy.size) },
                            onDragEnd: persistPosition
                        )
                    } else {
                        CollapsedProfilePill(
                            account: account,
                            onExpand: { quickBarExpanded = true },
                            onDrag: { delta in movePill(by: delta, in: proxy.size) },
                            onDragEnd: persistPosition
                        )
                    }
                }
                .background(
                    GeometryReader { pillProxy in
                        Color.clear.onAppear { pillSize = pillProxy.size }
                            .onChange(of: pillProxy.size) { _, newSize in pillSize = newSize }
                    }
                )
                .offset(x: offsetX, y: offsetY)
            }
            .padding(12)
        }
        .onAppear {
            xFraction = CGFloat(UserDefaults.standard.float(forKey: Self.xKey))
            yFraction = CGFloat(UserDefaults.standard.float(forKey: Self.yKey))
            if UserDefaults.standard.object(forKey: Self.xKey) == nil { xFraction = 1 }
            if UserDefaults.standard.object(forKey: Self.yKey) == nil { yFraction = 0.02 }
        }
    }

    private func movePill(by delta: CGSize, in container: CGSize) {
        let maxX = max(0, container.width - pillSize.width)
        let maxY = max(0, container.height - pillSize.height)
        let currentX = xFraction * maxX + delta.width
        let currentY = yFraction * maxY + delta.height
        xFraction = maxX > 0 ? min(1, max(0, currentX / maxX)) : 0
        yFraction = maxY > 0 ? min(1, max(0, currentY / maxY)) : 0
    }

    private func persistPosition() {
        UserDefaults.standard.set(Float(xFraction), forKey: Self.xKey)
        UserDefaults.standard.set(Float(yFraction), forKey: Self.yKey)
    }

    private func goBackOrHome() {
        if let webView = state.webViewManager.webView(for: account.id), webView.canGoBack {
            webView.goBack()
        } else {
            state.returnToHome()
        }
    }

    private func syncUsage() {
        if let webView = state.webViewManager.webView(for: account.id) {
            state.webViewManager.scanUsageNow(webView)
        }
    }
}

struct MuseWebViewContainer: UIViewRepresentable {
    @EnvironmentObject private var state: AppState
    var account: MuseAccount
    var onProgress: (Int) -> Void

    func makeUIView(context: Context) -> WKWebView {
        let appState = state
        let manager = state.webViewManager
        let webView = manager.getOrCreateWebView(
            account: account,
            onProgressChanged: onProgress,
            onUsageCaptured: { [weak appState] quota, manual in
                appState?.handleUsageCaptured(accountId: account.id, quota: quota, isManual: manual)
            },
            onUsageSyncFailed: { [weak appState] in appState?.handleUsageSyncFailed() },
            onRendererGone: { [weak appState] in
                appState?.warmAccountIds = appState?.webViewManager.warmAccountIds ?? []
                if appState?.activeAccountId == account.id {
                    appState?.renderEpoch += 1
                }
            },
            onIdentityDetected: { [weak appState] name in
                appState?.updateAccountField(account.id) { $0.detectedName = name }
            },
            onSessionStatus: { [weak appState] vmState, vmName, expired in
                appState?.updateAccountField(account.id) {
                    if let vmState = vmState { $0.vmState = vmState }
                    if let vmName = vmName { $0.vmName = vmName }
                    $0.sessionExpired = expired
                }
            },
            onIncomingMessage: { [weak appState] preview in
                guard let appState = appState else { return }
                if appState.activeAccountId != account.id {
                    appState.updateAccountField(account.id) { $0.unreadCount += 1 }
                    MuseNotificationHelper.showIncomingMessage(accountId: account.id, accountLabel: account.label, preview: preview)
                }
            },
            onApprovalsUpdated: { [weak appState] count in
                appState?.updateAccountField(account.id) { $0.pendingApprovalsCount = count }
                if count > 0 {
                    MuseNotificationHelper.showApprovalAlert(accountId: account.id, accountLabel: account.label, count: count)
                }
            },
            onScheduledTasksUpdated: { [weak appState] tasks in
                appState?.updateAccountField(account.id) { $0.scheduledTasks = tasks }
            },
            onToast: { [weak appState] message in appState?.showToast(message) }
        )
        if webView.url == nil || webView.url?.absoluteString == "about:blank" {
            webView.load(URLRequest(url: URL(string: account.targetUrl)!))
        }
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        if webView.url == nil {
            webView.load(URLRequest(url: URL(string: account.targetUrl)!))
        }
    }

    static func dismantleUIView(_ webView: WKWebView, coordinator: ()) {
        webView.removeFromSuperview()
    }
}

struct CollapsedProfilePill: View {
    var account: MuseAccount
    var onExpand: () -> Void
    var onDrag: (CGSize) -> Void
    var onDragEnd: () -> Void
    @State private var dragDistance: CGFloat = 0
    @State private var lastTranslation: CGSize = .zero

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "ellipsis")
                .font(.system(size: 14))
                .foregroundColor(MuseColors.workspaceTextMuted)
            Circle()
                .fill(account.accentColor)
                .frame(width: 8, height: 8)
            Text(pillLabel)
                .font(MuseFont.labelLarge())
                .foregroundColor(MuseColors.workspaceTextPrimary)
                .lineLimit(1)
                .frame(maxWidth: 165)
        }
        .frame(height: 38)
        .padding(.leading, 8)
        .padding(.trailing, 12)
        .background(MuseColors.surfaceGlass)
        .clipShape(Capsule())
        .overlay(Capsule().stroke(MuseColors.workspaceBorder, lineWidth: 1))
        .shadow(color: .black.opacity(0.3), radius: 6, x: 0, y: 3)
        .contentShape(Capsule())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    let total = abs(value.translation.width) + abs(value.translation.height)
                    dragDistance = total
                    if total > 8 {
                        let delta = CGSize(
                            width: value.translation.width - lastTranslation.width,
                            height: value.translation.height - lastTranslation.height
                        )
                        lastTranslation = value.translation
                        onDrag(delta)
                    }
                }
                .onEnded { value in
                    if abs(value.translation.width) + abs(value.translation.height) <= 8 {
                        onExpand()
                    } else {
                        onDragEnd()
                    }
                    dragDistance = 0
                    lastTranslation = .zero
                }
        )
    }

    private var pillLabel: String {
        if let weekly = account.usageQuota?.weeklyUsedPercent {
            return "\(account.label) • \(weekly)%"
        }
        return account.label
    }
}

struct ExpandedQuickBar: View {
    @EnvironmentObject private var state: AppState
    var account: MuseAccount
    var onBack: () -> Void
    var onSwitchAccount: (MuseAccount) -> Void
    var onSyncUsage: () -> Void
    var onWebAction: (String) -> Void
    var onReload: () -> Void
    var onCollapse: () -> Void
    var onDrag: (CGSize) -> Void
    var onDragEnd: () -> Void
    @State private var lastTranslation: CGSize = .zero

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 2) {
                Image(systemName: "ellipsis")
                    .font(.system(size: 16))
                    .foregroundColor(MuseColors.workspaceTextMuted)
                    .padding(.leading, 4)
                QuickBarIconButton(systemName: "chevron.left", tint: MuseColors.workspaceTextPrimary, label: "Kembali ke daftar akun", action: onBack)
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 6) {
                        Circle().fill(account.accentColor).frame(width: 7, height: 7)
                        Text(account.label)
                            .font(MuseFont.labelLarge())
                            .foregroundColor(MuseColors.workspaceTextPrimary)
                            .lineLimit(1)
                    }
                    Text("muse.ai")
                        .font(MuseFont.bodySmall())
                        .foregroundColor(MuseColors.workspaceTextSecondary)
                }
                .frame(maxWidth: 110, alignment: .leading)
                .padding(.horizontal, 4)
                Menu {
                    ForEach(state.accounts) { item in
                        Button(item.id == account.id ? "\(item.label) (Aktif)" : item.label) {
                            onSwitchAccount(item)
                        }
                    }
                } label: {
                    ZStack {
                        Circle().fill(Color.clear).frame(width: 44, height: 44)
                        Image(systemName: "arrow.left.arrow.right")
                            .font(.system(size: 17))
                            .foregroundColor(MuseColors.yellow)
                    }
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel("Pindah akun cepat")
                QuickBarIconButton(systemName: "chart.bar", tint: MuseColors.mintPrimary, label: "Sinkronkan kuota Muse", action: onSyncUsage)
                QuickBarIconButton(systemName: "arrow.clockwise", tint: MuseColors.workspaceTextPrimary, label: "Muat ulang halaman", action: onReload)
                QuickBarIconButton(systemName: "xmark", tint: MuseColors.workspaceTextSecondary, label: "Lipat quick-bar", action: onCollapse)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            HStack(spacing: 6) {
                WebShortcutChip(label: "Chats", icon: "message", action: { onWebAction("hatch-chat-switcher-trigger") })
                WebShortcutChip(label: "Search", icon: "magnifyingglass", action: { onWebAction("hatch-nav-search") })
                WebShortcutChip(label: "Settings", icon: "ellipsis", action: { onWebAction("hatch-dock-more") })
            }
            .padding(.horizontal, 6)
            .padding(.top, 2)
            .padding(.bottom, 8)
        }
        .background(MuseColors.surfaceGlass)
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).stroke(MuseColors.workspaceBorder, lineWidth: 1))
        .shadow(color: .black.opacity(0.3), radius: 8, x: 0, y: 4)
        .gesture(
            DragGesture()
                .onChanged { value in
                    let delta = CGSize(
                        width: value.translation.width - lastTranslation.width,
                        height: value.translation.height - lastTranslation.height
                    )
                    lastTranslation = value.translation
                    onDrag(delta)
                }
                .onEnded { _ in
                    lastTranslation = .zero
                    onDragEnd()
                }
        )
    }
}

struct QuickBarIconButton: View {
    var systemName: String
    var tint: Color
    var label: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().fill(Color.clear).frame(width: 44, height: 44)
                Image(systemName: systemName)
                    .font(.system(size: 17))
                    .foregroundColor(tint)
            }
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

struct WebShortcutChip: View {
    var label: String
    var icon: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 16))
                Text(label).font(MuseFont.label())
            }
            .foregroundColor(MuseColors.inkOnMint)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(MuseColors.yellow)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .contentShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
    }
}
