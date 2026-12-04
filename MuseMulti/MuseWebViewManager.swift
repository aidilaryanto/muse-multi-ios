import Foundation
import SwiftUI
import UIKit
import WebKit

@MainActor
final class MuseWebViewManager: NSObject {
    static let maxWarmWebViews = 3
    static let bridgeName = "MuseContainerBridge"

    private var cachedWebViews: [String: WKWebView] = [:]
    private var warmOrder: [String] = []
    private var coordinators: [String: WebViewCoordinator] = [:]
    private var dataStores: [String: WKWebsiteDataStore] = [:]
    private var processPools: [String: WKProcessPool] = [:]
    private var cachedObserverSource: String?

    var isMultiProfileSupported: Bool { true }
    var warmAccountIds: Set<String> { Set(cachedWebViews.keys) }
    var warmCount: Int { cachedWebViews.count }

    func webView(for accountId: String) -> WKWebView? { cachedWebViews[accountId] }

    func dataStoreIdentifier(for accountId: String) -> UUID {
        let key = "muse_datastore_id_\(accountId)"
        if let raw = UserDefaults.standard.string(forKey: key), let uuid = UUID(uuidString: raw) {
            return uuid
        }
        let uuid = UUID()
        UserDefaults.standard.set(uuid.uuidString, forKey: key)
        return uuid
    }

    func dataStore(for accountId: String) -> WKWebsiteDataStore {
        if let existing = dataStores[accountId] { return existing }
        let store = WKWebsiteDataStore(forIdentifier: dataStoreIdentifier(for: accountId))
        dataStores[accountId] = store
        return store
    }

    func getOrCreateWebView(
        account: MuseAccount,
        onProgressChanged: @escaping (Int) -> Void,
        onUsageCaptured: @escaping (MuseUsageQuota, Bool) -> Void,
        onUsageSyncFailed: @escaping () -> Void,
        onRendererGone: @escaping () -> Void,
        onIdentityDetected: @escaping (String) -> Void,
        onSessionStatus: @escaping (String?, String?, Bool) -> Void,
        onIncomingMessage: @escaping (String) -> Void,
        onApprovalsUpdated: @escaping (Int) -> Void,
        onScheduledTasksUpdated: @escaping ([String]) -> Void,
        onToast: @escaping (String) -> Void
    ) -> WKWebView {
        if let existing = cachedWebViews[account.id] {
            warmOrder.removeAll { $0 == account.id }
            warmOrder.append(account.id)
            coordinators[account.id]?.refreshCallbacks(
                onProgressChanged: onProgressChanged,
                onUsageCaptured: onUsageCaptured,
                onUsageSyncFailed: onUsageSyncFailed,
                onRendererGone: onRendererGone,
                onIdentityDetected: onIdentityDetected,
                onSessionStatus: onSessionStatus,
                onIncomingMessage: onIncomingMessage,
                onApprovalsUpdated: onApprovalsUpdated,
                onScheduledTasksUpdated: onScheduledTasksUpdated,
                onToast: onToast
            )
            if existing.url == nil || existing.url?.absoluteString == "about:blank" {
                existing.load(URLRequest(url: URL(string: account.targetUrl)!))
            } else {
                existing.evaluateJavaScript("window.__museSyncUsageNow && window.__museSyncUsageNow(false)", completionHandler: nil)
            }
            return existing
        }

        evictOldestWarmIfNeeded(exceptId: account.id)
        let store = dataStore(for: account.id)
        let pool: WKProcessPool
        if let existingPool = processPools[account.id] {
            pool = existingPool
        } else {
            pool = WKProcessPool()
            processPools[account.id] = pool
        }

        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = store
        configuration.processPool = pool
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.userContentController.addUserScript(
            WKUserScript(source: observerSource(), injectionTime: .atDocumentEnd, forMainFrameOnly: true)
        )

        let coordinator = WebViewCoordinator(manager: self, accountId: account.id)
        coordinator.refreshCallbacks(
            onProgressChanged: onProgressChanged,
            onUsageCaptured: onUsageCaptured,
            onUsageSyncFailed: onUsageSyncFailed,
            onRendererGone: onRendererGone,
            onIdentityDetected: onIdentityDetected,
            onSessionStatus: onSessionStatus,
            onIncomingMessage: onIncomingMessage,
            onApprovalsUpdated: onApprovalsUpdated,
            onScheduledTasksUpdated: onScheduledTasksUpdated,
            onToast: onToast
        )
        configuration.userContentController.add(coordinator, name: Self.bridgeName)

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = coordinator
        webView.uiDelegate = coordinator
        webView.backgroundColor = MuseColors.obsidianBg.uiColor
        webView.scrollView.isScrollEnabled = true
        webView.allowsBackForwardNavigationGestures = true
        coordinator.attach(to: webView)

        coordinators[account.id] = coordinator
        cachedWebViews[account.id] = webView
        warmOrder.append(account.id)
        return webView
    }

    func triggerWebAction(accountId: String, testId: String) {
        guard let webView = cachedWebViews[accountId] else { return }
        let quoted = (try? JSONSerialization.data(withJSONObject: testId)).flatMap { String(data: $0, encoding: .utf8) } ?? "\"\(testId)\""
        let script = "(function(){var el=document.querySelector('[data-testid='+\(quoted)+']');if(el){el.click();return true;}return false;})()"
        webView.evaluateJavaScript(script, completionHandler: nil)
    }

    func scanUsageNow(_ webView: WKWebView) {
        let source = observerSource()
        webView.evaluateJavaScript(source) { _, _ in
            webView.evaluateJavaScript("window.__museSyncUsageNow && window.__museSyncUsageNow(true)", completionHandler: nil)
        }
    }

    func accountsWithCookies(_ accountIds: [String], completion: @escaping (Set<String>) -> Void) {
        let group = DispatchGroup()
        var found = Set<String>()
        let lock = NSLock()
        for id in accountIds {
            group.enter()
            dataStore(for: id).httpCookieStore.getAllCookies { cookies in
                if !cookies.isEmpty {
                    lock.lock()
                    found.insert(id)
                    lock.unlock()
                }
                group.leave()
            }
        }
        group.notify(queue: .main) { completion(found) }
    }

    func flushAllCookies() {
        // WKWebsiteDataStore persists cookies automatically; there is no flush API on iOS.
    }

    func pauseAllWebViews() {
        // WKWebView has no pause API; hidden web views stop painting on their own.
    }

    func resumeActiveWebView(_ accountId: String) {
        guard let webView = cachedWebViews[accountId] else { return }
        webView.evaluateJavaScript(
            "(function(){try{requestAnimationFrame(function(){if(document.documentElement){document.documentElement.style.opacity='0.999';requestAnimationFrame(function(){document.documentElement.style.opacity='';});}});}catch(e){}})()",
            completionHandler: nil
        )
    }

    func destroyWebView(_ profileId: String, clearCache: Bool = true) {
        guard let webView = cachedWebViews.removeValue(forKey: profileId) else { return }
        warmOrder.removeAll { $0 == profileId }
        coordinators.removeValue(forKey: profileId)
        webView.stopLoading()
        webView.load(URLRequest(url: URL(string: "about:blank")!))
        webView.configuration.userContentController.removeScriptMessageHandler(forName: Self.bridgeName)
        if clearCache {
            let types = WKWebsiteDataStore.allWebsiteDataTypes()
            dataStore(for: profileId).removeData(ofTypes: types, modifiedSince: .distantPast) {}
        }
    }

    func resetOrDeleteProfile(_ profileId: String) {
        destroyWebView(profileId, clearCache: true)
        let store = dataStore(for: profileId)
        store.httpCookieStore.getAllCookies { cookies in
            for cookie in cookies { store.httpCookieStore.delete(cookie) }
        }
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        store.removeData(ofTypes: types, modifiedSince: .distantPast) {}
        dataStores.removeValue(forKey: profileId)
        processPools.removeValue(forKey: profileId)
        WKWebsiteDataStore.remove(forIdentifier: dataStoreIdentifier(for: profileId)) { _ in }
    }

    func destroyAll() {
        for key in Array(cachedWebViews.keys) { destroyWebView(key, clearCache: false) }
    }

    private func evictOldestWarmIfNeeded(exceptId: String) {
        while cachedWebViews.count >= Self.maxWarmWebViews {
            guard let victim = warmOrder.first(where: { $0 != exceptId }) else { break }
            destroyWebView(victim, clearCache: false)
        }
    }

    private func observerSource() -> String {
        if let cached = cachedObserverSource { return cached }
        let loaded = Bundle.main.url(forResource: "MuseObserver", withExtension: "js")
            .flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
        cachedObserverSource = loaded
        return loaded
    }

    func handleBridgeMessage(accountId: String, body: [String: Any]) {
        guard let type = body["type"] as? String else { return }
        guard let coordinator = coordinators[accountId] else { return }
        switch type {
        case "onUsageParsed":
            guard let payload = body["payload"] as? String,
                  let data = payload.data(using: .utf8),
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }
            let quota = MuseUsageQuota(
                planName: json["planName"] as? String ?? "",
                weeklyUsedPercent: json["weeklyUsedPercent"] as? Int,
                weeklyResetText: json["weeklyResetText"] as? String ?? "",
                additionalUsedPercent: json["additionalUsedPercent"] as? Int,
                additionalLeftText: json["additionalLeftText"] as? String ?? "",
                additionalPermanent: json["additionalPermanent"] as? Bool ?? false,
                syncedAtEpochMs: Int64(Date().timeIntervalSince1970 * 1000)
            )
            if quota.weeklyUsedPercent == nil && quota.additionalUsedPercent == nil { return }
            coordinator.onUsageCaptured?(quota, body["isManual"] as? Bool ?? false)
        case "onSyncFailed":
            coordinator.onUsageSyncFailed?()
        case "onIdentityDetected":
            if let name = body["name"] as? String, !name.trimmingCharacters(in: .whitespaces).isEmpty {
                coordinator.onIdentityDetected?(name.trimmingCharacters(in: .whitespaces))
            }
        case "onSessionStatus":
            coordinator.onSessionStatus?(
                (body["vmState"] as? String)?.trimmingCharacters(in: .whitespaces),
                (body["vmName"] as? String)?.trimmingCharacters(in: .whitespaces),
                body["expired"] as? Bool ?? false
            )
        case "onIncomingMessage":
            coordinator.onIncomingMessage?(body["preview"] as? String ?? "")
        case "onApprovalsUpdated":
            coordinator.onApprovalsUpdated?(max(0, body["count"] as? Int ?? 0))
        case "onScheduledTasksUpdated":
            guard let raw = body["tasksJson"] as? String,
                  let data = raw.data(using: .utf8),
                  let list = try? JSONSerialization.jsonObject(with: data) as? [String] else { return }
            coordinator.onScheduledTasksUpdated?(list.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty })
        default:
            break
        }
    }
}

final class WebViewCoordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler, WKDownloadDelegate {
    weak var manager: MuseWebViewManager?
    let accountId: String
    private weak var webView: WKWebView?
    private var progressObservation: NSKeyValueObservation?
    private var lastDownloadFilename: String?

    var onProgressChanged: ((Int) -> Void)?
    var onUsageCaptured: ((MuseUsageQuota, Bool) -> Void)?
    var onUsageSyncFailed: (() -> Void)?
    var onRendererGone: (() -> Void)?
    var onIdentityDetected: ((String) -> Void)?
    var onSessionStatus: ((String?, String?, Bool) -> Void)?
    var onIncomingMessage: ((String) -> Void)?
    var onApprovalsUpdated: ((Int) -> Void)?
    var onScheduledTasksUpdated: (([String]) -> Void)?
    var onToast: ((String) -> Void)?

    init(manager: MuseWebViewManager, accountId: String) {
        self.manager = manager
        self.accountId = accountId
        super.init()
    }

    func refreshCallbacks(
        onProgressChanged: @escaping (Int) -> Void,
        onUsageCaptured: @escaping (MuseUsageQuota, Bool) -> Void,
        onUsageSyncFailed: @escaping () -> Void,
        onRendererGone: @escaping () -> Void,
        onIdentityDetected: @escaping (String) -> Void,
        onSessionStatus: @escaping (String?, String?, Bool) -> Void,
        onIncomingMessage: @escaping (String) -> Void,
        onApprovalsUpdated: @escaping (Int) -> Void,
        onScheduledTasksUpdated: @escaping ([String]) -> Void,
        onToast: @escaping (String) -> Void
    ) {
        self.onProgressChanged = onProgressChanged
        self.onUsageCaptured = onUsageCaptured
        self.onUsageSyncFailed = onUsageSyncFailed
        self.onRendererGone = onRendererGone
        self.onIdentityDetected = onIdentityDetected
        self.onSessionStatus = onSessionStatus
        self.onIncomingMessage = onIncomingMessage
        self.onApprovalsUpdated = onApprovalsUpdated
        self.onScheduledTasksUpdated = onScheduledTasksUpdated
        self.onToast = onToast
    }

    func attach(to webView: WKWebView) {
        self.webView = webView
        progressObservation = webView.observe(\.estimatedProgress, options: [.new]) { [weak self] view, _ in
            self?.onProgressChanged?(Int((view.estimatedProgress * 100).rounded()))
        }
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == MuseWebViewManager.bridgeName,
              let body = message.body as? [String: Any] else { return }
        Task { @MainActor in
            self.manager?.handleBridgeMessage(accountId: self.accountId, body: body)
        }
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, preferences: WKWebpagePreferences, decisionHandler: @escaping (WKNavigationActionPolicy, WKWebpagePreferences) -> Void) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.cancel, preferences)
            return
        }
        if navigationAction.shouldPerformDownload {
            decisionHandler(.download, preferences)
            return
        }
        let scheme = url.scheme?.lowercased() ?? ""
        if scheme != "https" && scheme != "http" {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
            decisionHandler(.cancel, preferences)
            return
        }
        decisionHandler(.allow, preferences)
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse, decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        if navigationResponse.canShowMIMEType {
            decisionHandler(.allow)
        } else {
            decisionHandler(.download)
        }
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        download.delegate = self
    }

    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        download.delegate = self
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard let host = webView.url?.host, host.contains("muse.ai") else { return }
        Task { @MainActor in
            guard let source = Bundle.main.url(forResource: "MuseObserver", withExtension: "js")
                    .flatMap({ try? String(contentsOf: $0, encoding: .utf8) }) else { return }
            webView.evaluateJavaScript(source, completionHandler: nil)
        }
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        Task { @MainActor in
            self.manager?.destroyWebView(self.accountId, clearCache: false)
            self.onRendererGone?()
        }
    }

    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse, suggestedFilename: String, completionHandler: @escaping (URL?) -> Void) {
        let folder: URL
        if let downloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first {
            folder = downloads
        } else {
            folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
                .appendingPathComponent("Downloads", isDirectory: true)
        }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        lastDownloadFilename = suggestedFilename
        completionHandler(folder.appendingPathComponent(suggestedFilename))
    }

    func downloadDidFinish(_ download: WKDownload) {
        onToast?("Unduhan selesai: \(lastDownloadFilename ?? "file")")
    }

    func webView(_ webView: WKWebView, download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        onToast?("Gagal memulai unduhan")
    }
}

extension Color {
    var uiColor: UIColor { UIColor(self) }
}
