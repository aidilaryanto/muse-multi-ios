import SwiftUI

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }
}

enum MuseColors {
    static let canvasBg = Color(hex: 0xFAF4DF)
    static let surfaceWhite = Color.white
    static let surfaceSand = Color(hex: 0xEFE7CB)
    static let ink = Color(hex: 0x1B1B1F)

    static let textPrimary = Color(hex: 0x1B1B1F)
    static let textSecondary = Color(hex: 0x46443C)
    static let textMuted = Color(hex: 0x5E5A4D)

    static let teal = Color(hex: 0x2A7566)
    static let tealDeep = Color(hex: 0x1F5E52)
    static let tealSoft = Color(hex: 0xBFE3D8)
    static let tealBg = Color(hex: 0xE6F4EF)
    static let tealInk = Color(hex: 0x14493F)

    static let yellow = Color(hex: 0xF6B531)
    static let yellowSoft = Color(hex: 0xFFE08A)
    static let yellowBg = Color(hex: 0xFFF6D4)
    static let yellowInk = Color(hex: 0x5C3D00)

    static let pink = Color(hex: 0xF4768B)
    static let pinkSoft = Color(hex: 0xFFC9D2)
    static let pinkBg = Color(hex: 0xFFEDEF)
    static let pinkDeep = Color(hex: 0xA3203E)

    static let lavender = Color(hex: 0xAFAAF5)
    static let lavenderSoft = Color(hex: 0xD5D2FF)
    static let lavenderBg = Color(hex: 0xEEEDFF)
    static let lavenderDeep = Color(hex: 0x4F49C4)

    static let orange = Color(hex: 0xF59A5B)
    static let orangeSoft = Color(hex: 0xFFD2AE)
    static let orangeBg = Color(hex: 0xFFEBDB)
    static let orangeInk = Color(hex: 0x6E3300)

    static let borderSubtle = Color(hex: 0x1B1B1F, alpha: 0.12)
    static let borderStrong = Color(hex: 0x1B1B1F, alpha: 0.22)

    static let obsidianBg = Color(hex: 0x060A07)
    static let surfaceGlass = Color(hex: 0x1B1B1F, alpha: 0.92)
    static let surfaceElevated = Color(hex: 0x141816)
    static let mintPrimary = Color(hex: 0x7BF1A8)
    static let mintBright = Color(hex: 0xA3F7BE)
    static let inkOnMint = Color(hex: 0x06110A)
    static let workspaceTextPrimary = Color(hex: 0xF7F7F5)
    static let workspaceTextSecondary = Color(hex: 0xB7C0B9)
    static let workspaceTextMuted = Color(hex: 0x8A948D)
    static let workspaceBorder = Color.white.opacity(0.2)

    static let statusActive = teal
    static let statusNew = yellow
    static let dangerRed = Color(hex: 0xE5506A)
    static let dangerInk = Color(hex: 0x8F1530)
    static let dockUnselected = Color(hex: 0xCFCBB8)
    static let dockUnselectedText = Color(hex: 0xE8E4D2)
}

enum MuseFont {
    static func display(_ size: CGFloat = 32) -> Font { .system(size: size, weight: .heavy) }
    static func headline(_ size: CGFloat = 22) -> Font { .system(size: size, weight: .heavy) }
    static func title(_ size: CGFloat = 16) -> Font { .system(size: size, weight: .bold) }
    static func titleSmall(_ size: CGFloat = 14) -> Font { .system(size: size, weight: .bold) }
    static func body(_ size: CGFloat = 14) -> Font { .system(size: size, weight: .medium) }
    static func bodySmall(_ size: CGFloat = 12) -> Font { .system(size: size, weight: .medium) }
    static func labelLarge(_ size: CGFloat = 13) -> Font { .system(size: size, weight: .bold) }
    static func label(_ size: CGFloat = 11) -> Font { .system(size: size, weight: .bold) }
}

struct BentoCard<Content: View>: View {
    var containerColor: Color = MuseColors.surfaceWhite
    var borderColor: Color = MuseColors.borderSubtle
    var borderWidth: CGFloat = 1
    var cornerRadius: CGFloat = 24
    var shadowRadius: CGFloat = 2
    var content: Content

    init(
        containerColor: Color = MuseColors.surfaceWhite,
        borderColor: Color = MuseColors.borderSubtle,
        borderWidth: CGFloat = 1,
        cornerRadius: CGFloat = 24,
        shadowRadius: CGFloat = 2,
        @ViewBuilder content: () -> Content
    ) {
        self.containerColor = containerColor
        self.borderColor = borderColor
        self.borderWidth = borderWidth
        self.cornerRadius = cornerRadius
        self.shadowRadius = shadowRadius
        self.content = content()
    }

    var body: some View {
        content
            .background(containerColor)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
            .overlay(RoundedRectangle(cornerRadius: cornerRadius).stroke(borderColor, lineWidth: borderWidth))
            .shadow(color: .black.opacity(0.08), radius: shadowRadius, x: 0, y: 1)
    }
}

func formatCompactDuration(_ totalSeconds: Int64) -> String {
    if totalSeconds <= 0 { return "0m" }
    let hours = totalSeconds / 3600
    let minutes = (totalSeconds % 3600) / 60
    let seconds = totalSeconds % 60
    if hours > 0 { return "\(hours)j \(minutes)m" }
    if minutes > 0 { return "\(minutes)m" }
    return "\(seconds)d"
}

func formatBytes(_ bytes: Int64) -> String {
    if bytes <= 0 { return "0 KB" }
    let kb = Double(bytes) / 1024
    let mb = kb / 1024
    let gb = mb / 1024
    if gb >= 1 { return String(format: "%.2f GB", gb) }
    if mb >= 1 { return String(format: "%.1f MB", mb) }
    return String(format: "%.0f KB", kb)
}
