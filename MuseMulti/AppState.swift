import Foundation
import SwiftUI

@MainActor
final class AppState: NSObject, ObservableObject {
    @Published var accounts: [MuseAccount] = []
    @Published var selectedTab: HomeTab = .ACCOUNTS
    @Published var selectedFilter: AccountFilter = .ALL
    @Published var activeAccountId: String?
    @Published var showAddSheet = false
    @Published var telemetry = HomeTelemetry()
    @Published var dailyActivity: [DailyActivityPoint] = []
    @Published var cookieAccountIds: Set<String> = []
    @Published var warmAccountIds: Set<String> = []
    @Published var renderEpoch = 0
    @Published var toastMessage: String?

    let repository = AccountRepository()
    let telemetryCollector = TelemetryCollector()
    let webViewManager = MuseWebViewManager()

    private var sessionStart: Date?
    private var telemetryTask: Task<Void, Never>?
    private var toastTask: Task<Void, Never>?

    var activeAccount: MuseAccount? {
        accounts.first { $0.id == activeAccountId }
    }

    override init() {
        super.init()
        accounts = repository.loadAccounts()
        dailyActivity = repository.loadRecentDailyActivity()
        MuseNotificationHelper.requestAuthorizationIfNeeded()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleOpenAccountNotification(_:)),
            name: .museOpenAccount,
            object: nil
        )
        refreshTelemetry(probeNetwork: true, checkCookies: true)
    }

    @objc private func handleOpenAccountNotification(_ note: Notification) {
        guard let id = note.object as? String,
              let target = accounts.first(where: { $0.id == id }) else { return }
        openAccount(target)
    }

    func refreshTelemetry(probeNetwork: Bool, checkCookies: Bool = true) {
        Task {
            warmAccountIds = webViewManager.warmAccountIds
            if checkCookies {
                let ids = accounts.map { $0.id }
                webViewManager.accountsWithCookies(ids) { [weak self] found in
                    Task { @MainActor in self?.cookieAccountIds = found }
                }
                dailyActivity = repository.loadRecentDailyActivity()
            }
            var snapshot = telemetryCollector.collectLocalSnapshot(
                multiProfileSupported: true,
                warmWebViewCount: warmAccountIds.count,
                cookieProfileCount: cookieAccountIds.count,
                previous: telemetry
            )
            if probeNetwork {
                snapshot.isProbing = true
                telemetry = snapshot
                telemetry = await telemetryCollector.probeMuseEndpoint(snapshot)
            } else {
                telemetry = snapshot
            }
        }
    }

    func startTelemetryLoop() {
        stopTelemetryLoop()
        telemetryTask = Task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 5_000_000_000)
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    if self.activeAccountId == nil && self.selectedTab != .ACCOUNTS {
                        self.refreshTelemetry(probeNetwork: false, checkCookies: false)
                    }
                }
            }
        }
    }

    func stopTelemetryLoop() {
        telemetryTask?.cancel()
        telemetryTask = nil
    }

    func showToast(_ message: String) {
        toastMessage = message
        toastTask?.cancel()
        toastTask = Task {
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            await MainActor.run { if self.toastMessage == message { self.toastMessage = nil } }
        }
    }

    func openAccount(_ account: MuseAccount) {
        if activeAccountId != nil && activeAccountId != account.id {
            flushSessionDuration()
        }
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        updateAccounts { list in
            list.map { item in
                if item.id == account.id {
                    var copy = item
                    copy.status = .ACTIVE
                    copy.lastOpenedText = repository.formatOpenedTimestamp()
                    copy.openCount += 1
                    copy.lastOpenedEpochMs = nowMs
                    copy.unreadCount = 0
                    return copy
                }
                return item
            }
        }
        repository.recordDailyOpen()
        dailyActivity = repository.loadRecentDailyActivity()
        sessionStart = Date()
        activeAccountId = account.id
    }

    func createAndOpenAccount(label: String, accentId: String) {
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        let account = MuseAccount(
            id: repository.newProfileId(),
            label: label,
            status: .ACTIVE,
            accentId: accentId,
            lastOpenedText: repository.formatOpenedTimestamp(),
            openCount: 1,
            lastOpenedEpochMs: nowMs
        )
        accounts.append(account)
        repository.saveAccounts(accounts)
        repository.recordDailyOpen()
        dailyActivity = repository.loadRecentDailyActivity()
        sessionStart = Date()
        activeAccountId = account.id
    }

    func renameAccount(_ account: MuseAccount, newLabel: String) {
        updateAccountField(account.id) { $0.label = newLabel }
    }

    func resetAccountSession(_ account: MuseAccount) {
        if activeAccountId == account.id {
            flushSessionDuration()
            activeAccountId = nil
        }
        webViewManager.resetOrDeleteProfile(account.id)
        warmAccountIds = webViewManager.warmAccountIds
        updateAccountField(account.id) {
            $0.status = .NEW
            $0.lastOpenedText = "Sesi direset"
            $0.usageQuota = nil
        }
        refreshTelemetry(probeNetwork: false, checkCookies: true)
    }

    func deleteAccount(_ account: MuseAccount) {
        if activeAccountId == account.id {
            sessionStart = nil
            activeAccountId = nil
        }
        webViewManager.resetOrDeleteProfile(account.id)
        warmAccountIds = webViewManager.warmAccountIds
        accounts.removeAll { $0.id == account.id }
        repository.saveAccounts(accounts)
        refreshTelemetry(probeNetwork: false, checkCookies: true)
    }

    func closeWarmTab(_ account: MuseAccount) {
        webViewManager.destroyWebView(account.id, clearCache: false)
        warmAccountIds = webViewManager.warmAccountIds
        refreshTelemetry(probeNetwork: false, checkCookies: false)
    }

    func closeAllWarmTabs() {
        webViewManager.destroyAll()
        warmAccountIds = webViewManager.warmAccountIds
        refreshTelemetry(probeNetwork: false, checkCookies: false)
    }

    func returnToHome() {
        flushSessionDuration()
        webViewManager.flushAllCookies()
        webViewManager.pauseAllWebViews()
        activeAccountId = nil
        refreshTelemetry(probeNetwork: true, checkCookies: true)
    }

    func flushSessionDuration() {
        guard let id = activeAccountId, let start = sessionStart else { return }
        let elapsed = max(0, Int64(Date().timeIntervalSince(start)))
        sessionStart = nil
        guard elapsed > 0 else { return }
        updateAccountField(id) { $0.totalSessionSeconds += elapsed }
    }

    func handleUsageCaptured(accountId: String, quota: MuseUsageQuota, isManual: Bool) {
        guard let target = accounts.first(where: { $0.id == accountId }) else { return }
        var normalized = quota
        normalized.syncedAtText = repository.formatSyncTimestamp()
        normalized.syncedAtEpochMs = Int64(Date().timeIntervalSince1970 * 1000)
        updateAccountField(accountId) { $0.usageQuota = normalized }
        if isManual {
            var parts: [String] = []
            if let weekly = normalized.weeklyUsedPercent { parts.append("Weekly \(weekly)%") }
            if let extra = normalized.additionalUsedPercent { parts.append("Extra \(extra)%") }
            let suffix = parts.isEmpty ? "" : ": " + parts.joined(separator: " • ")
            showToast("Kuota \(target.label) tersimpan\(suffix)")
        }
    }

    func handleUsageSyncFailed() {
        showToast("Pastikan akun sudah login di muse.ai untuk sync kuota.")
    }

    func updateAccountField(_ accountId: String, transform: (inout MuseAccount) -> Void) {
        updateAccounts { list in
            list.map { item in
                if item.id == accountId {
                    var copy = item
                    transform(&copy)
                    return copy
                }
                return item
            }
        }
    }

    private func updateAccounts(_ transform: ([MuseAccount]) -> [MuseAccount]) {
        accounts = transform(accounts)
        repository.saveAccounts(accounts)
    }
}
