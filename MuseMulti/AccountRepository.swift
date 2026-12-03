import Foundation

final class AccountRepository {
    private let defaults = UserDefaults.standard
    private static let accountsKey = "accounts_json"
    private static let dailyOpensKey = "daily_opens_json"

    func loadAccounts() -> [MuseAccount] {
        guard defaults.object(forKey: Self.accountsKey) != nil else {
            let initial = [MuseAccount(id: "muse_profile_1", label: "Muse 1", status: .NEW, accentId: AccentPreset.TEAL.id, lastOpenedText: "Belum dibuka")]
            saveAccounts(initial)
            return initial
        }
        guard let raw = defaults.string(forKey: Self.accountsKey),
              let data = raw.data(using: .utf8) else { return [] }
        return (try? JSONDecoder().decode([MuseAccount].self, from: data)) ?? []
    }

    func saveAccounts(_ accounts: [MuseAccount]) {
        guard let data = try? JSONEncoder().encode(accounts),
              let raw = String(data: data, encoding: .utf8) else { return }
        defaults.set(raw, forKey: Self.accountsKey)
    }

    func recordDailyOpen() {
        let key = Self.dayKey(Date())
        var map = loadDailyMap()
        map[key] = (map[key] ?? 0) + 1
        let valid = Set(recentDayKeys(14))
        let trimmed = map.filter { valid.contains($0.key) }
        saveDailyMap(trimmed)
    }

    func loadRecentDailyActivity(days: Int = 7) -> [DailyActivityPoint] {
        let map = loadDailyMap()
        let labelFormatter = DateFormatter()
        labelFormatter.locale = Locale(identifier: "id_ID")
        labelFormatter.dateFormat = "EEE"
        var calendar = Calendar.current
        calendar.timeZone = .current
        var points: [DailyActivityPoint] = []
        for offset in (0..<days).reversed() {
            guard let date = calendar.date(byAdding: .day, value: -offset, to: Date()) else { continue }
            let label = labelFormatter.string(from: date).replacingOccurrences(of: ".", with: "")
            points.append(DailyActivityPoint(dayLabel: String(label.prefix(3)), count: map[Self.dayKey(date)] ?? 0))
        }
        return points
    }

    private func loadDailyMap() -> [String: Int] {
        guard let raw = defaults.string(forKey: Self.dailyOpensKey),
              let data = raw.data(using: .utf8) else { return [:] }
        return (try? JSONDecoder().decode([String: Int].self, from: data)) ?? [:]
    }

    private func saveDailyMap(_ map: [String: Int]) {
        guard let data = try? JSONEncoder().encode(map),
              let raw = String(data: data, encoding: .utf8) else { return }
        defaults.set(raw, forKey: Self.dailyOpensKey)
    }

    private static func dayKey(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    private func recentDayKeys(_ days: Int) -> [String] {
        var keys: [String] = []
        for offset in (0..<days).reversed() {
            if let date = Calendar.current.date(byAdding: .day, value: -offset, to: Date()) {
                keys.append(Self.dayKey(date))
            }
        }
        return keys
    }

    func nextSuggestedLabel(accounts: [MuseAccount]) -> String {
        let existing = Set(accounts.map { $0.label.trimmingCharacters(in: .whitespaces).lowercased() })
        var index = 1
        while existing.contains("muse \(index)") { index += 1 }
        return "Muse \(index)"
    }

    func newProfileId() -> String {
        "muse_" + UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(12).lowercased()
    }

    func formatOpenedTimestamp() -> String {
        "Dibuka " + Self.idTimestamp(Date())
    }

    func formatSyncTimestamp() -> String {
        Self.idTimestamp(Date())
    }

    private static func idTimestamp(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "id_ID")
        formatter.dateFormat = "dd MMM, HH:mm"
        return formatter.string(from: date)
    }
}
