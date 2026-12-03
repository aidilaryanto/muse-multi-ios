import Foundation
import UserNotifications

enum MuseNotificationHelper {
    static let accountIdKey = "accountId"
    private static let askedKey = "muse_notifications_asked"

    static func requestAuthorizationIfNeeded() {
        guard !UserDefaults.standard.bool(forKey: askedKey) else { return }
        UserDefaults.standard.set(true, forKey: askedKey)
        UNUserNotificationCenter.current().requestAuthorization(options: [.banner, .sound, .badge]) { _, _ in }
    }

    static func showIncomingMessage(accountId: String, accountLabel: String, preview: String) {
        let body = preview.trimmingCharacters(in: .whitespacesAndNewlines)
        let content = UNMutableNotificationContent()
        content.title = "\(accountLabel) • Pesan Baru"
        content.body = body.isEmpty ? "Ada pesan baru di akun \(accountLabel)" : body
        content.sound = .default
        content.userInfo = [accountIdKey: accountId]
        let request = UNNotificationRequest(
            identifier: "msg_\(accountId)",
            content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        )
        UNUserNotificationCenter.current().add(request)
    }

    static func showApprovalAlert(accountId: String, accountLabel: String, count: Int) {
        guard count > 0 else { return }
        let content = UNMutableNotificationContent()
        content.title = "\(accountLabel) • Approval Dibutuhkan"
        content.body = "\(count) permintaan persetujuan menunggu di \(accountLabel)"
        content.sound = .default
        content.userInfo = [accountIdKey: accountId]
        let request = UNNotificationRequest(
            identifier: "appr_\(accountId)",
            content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        )
        UNUserNotificationCenter.current().add(request)
    }
}

final class MuseNotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        if let accountId = response.notification.request.content.userInfo[MuseNotificationHelper.accountIdKey] as? String {
            NotificationCenter.default.post(name: .museOpenAccount, object: accountId)
        }
        completionHandler()
    }
}

extension Notification.Name {
    static let museOpenAccount = Notification.Name("museOpenAccount")
}
