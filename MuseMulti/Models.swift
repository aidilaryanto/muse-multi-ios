import SwiftUI

enum AccountStatus: String, Codable, CaseIterable {
    case ACTIVE
    case NEW

    var label: String {
        switch self {
        case .ACTIVE: return "Sesi Aktif"
        case .NEW: return "Baru"
        }
    }
}

enum AccountFilter: String, Codable, CaseIterable {
    case ALL
    case ACTIVE
    case NEW

    var label: String {
        switch self {
        case .ALL: return "Semua"
        case .ACTIVE: return "Aktif"
        case .NEW: return "Baru"
        }
    }
}

enum HomeTab: String, Codable, CaseIterable {
    case ACCOUNTS
    case MONITOR
    case SESSIONS

    var label: String {
        switch self {
        case .ACCOUNTS: return "Akun"
        case .MONITOR: return "Monitor"
        case .SESSIONS: return "Sesi"
        }
    }
}

enum AccentPreset: String, Codable, CaseIterable {
    case TEAL
    case YELLOW
    case PINK
    case LAVENDER
    case ORANGE
    case CYAN

    var id: String {
        switch self {
        case .TEAL: return "mint"
        case .YELLOW: return "amber"
        case .PINK: return "coral"
        case .LAVENDER: return "lavender"
        case .ORANGE: return "emerald"
        case .CYAN: return "cyan"
        }
    }

    var label: String {
        switch self {
        case .TEAL: return "Teal"
        case .YELLOW: return "Yellow"
        case .PINK: return "Pink"
        case .LAVENDER: return "Violet"
        case .ORANGE: return "Orange"
        case .CYAN: return "Sky"
        }
    }

    var color: Color {
        switch self {
        case .TEAL: return Color(hex: 0x2A7566)
        case .YELLOW: return Color(hex: 0xF6B531)
        case .PINK: return Color(hex: 0xF4768B)
        case .LAVENDER: return Color(hex: 0x4F49C4)
        case .ORANGE: return Color(hex: 0xF59A5B)
        case .CYAN: return Color(hex: 0x0284C7)
        }
    }

    static func fromId(_ id: String) -> AccentPreset {
        allCases.first { $0.id == id } ?? .TEAL
    }
}

struct MuseUsageQuota: Codable, Equatable {
    var planName: String = ""
    var weeklyUsedPercent: Int?
    var weeklyResetText: String = ""
    var additionalUsedPercent: Int?
    var additionalLeftText: String = ""
    var additionalPermanent: Bool = false
    var syncedAtEpochMs: Int64 = 0
    var syncedAtText: String = ""
}

struct MuseAccount: Codable, Equatable, Identifiable {
    static let museBaseURL = "https://muse.ai"

    var id: String
    var label: String
    var status: AccountStatus = .NEW
    var accentId: String = AccentPreset.TEAL.id
    var lastOpenedText: String = "Belum dibuka"
    var targetUrl: String = museBaseURL
    var openCount: Int = 0
    var totalSessionSeconds: Int64 = 0
    var lastOpenedEpochMs: Int64 = 0
    var usageQuota: MuseUsageQuota?
    var detectedName: String?
    var vmState: String?
    var vmName: String?
    var sessionExpired: Bool = false
    var unreadCount: Int = 0
    var pendingApprovalsCount: Int = 0
    var scheduledTasks: [String] = []

    var accent: AccentPreset { AccentPreset.fromId(accentId) }
    var accentColor: Color { accent.color }

    var initials: String {
        let parts = label.trimmingCharacters(in: .whitespaces).split(separator: " ").filter { !$0.isEmpty }.prefix(2)
        let joined = parts.compactMap { $0.first.map { String($0).uppercased() } }.joined()
        return joined.isEmpty ? "M" : joined
    }
}

struct DailyActivityPoint: Codable, Equatable {
    var dayLabel: String
    var count: Int
}

struct HomeTelemetry: Equatable {
    var appHeapUsedMb: Int = 0
    var appHeapMaxMb: Int = 1
    var deviceRamUsedGb: Double = 0
    var deviceRamTotalGb: Double = 0
    var deviceRamPercent: Int = 0
    var profileStorageBytes: Int64 = 0
    var deviceFreeGb: Double = 0
    var webViewVersion: String = "-"
    var multiProfileSupported: Bool = true
    var warmWebViewCount: Int = 0
    var cookieProfileCount: Int = 0
    var museOnline: Bool?
    var museLatencyMs: Int64?
    var museHttpStatus: Int?
    var isProbing: Bool = false
    var lastUpdatedText: String = "-"
}
