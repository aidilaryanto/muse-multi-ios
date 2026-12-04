import SwiftUI

struct MonitorHeaderBlock: View {
    var eyebrow: String
    var title: String
    var subtitle: String
    var telemetry: HomeTelemetry
    var onRefresh: () -> Void
    @State private var pulseOpacity = 1.0

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text(eyebrow)
                    .font(MuseFont.label())
                    .tracking(0.7)
                    .foregroundColor(MuseColors.textSecondary)
                Spacer()
                HStack(spacing: 5) {
                    Circle()
                        .fill(MuseColors.tealDeep)
                        .frame(width: 6, height: 6)
                        .opacity(pulseOpacity)
                    Text(telemetry.isProbing ? "SYNC..." : "LIVE • \(telemetry.lastUpdatedText)")
                        .font(MuseFont.label())
                        .foregroundColor(MuseColors.yellowInk)
                        .lineLimit(1)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(MuseColors.yellowSoft)
                .clipShape(Capsule())
            }
            .padding(.horizontal, 4)
            .onAppear {
                withAnimation(.easeInOut(duration: 1).repeatForever(autoreverses: true)) {
                    pulseOpacity = 0.45
                }
            }

            ZStack(alignment: .topTrailing) {
                RoundedRectangle(cornerRadius: 28)
                    .fill(MuseColors.teal)
                Circle()
                    .fill(MuseColors.yellow)
                    .frame(width: 125, height: 125)
                    .offset(x: 34, y: -42)
                Circle()
                    .fill(MuseColors.pink)
                    .frame(width: 104, height: 104)
                    .offset(x: -74, y: 56)
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 16)
                            .fill(MuseColors.canvasBg)
                            .frame(width: 46, height: 46)
                        Image(systemName: "point.3.connected.trianglepath.dotted")
                            .font(.system(size: 24))
                            .foregroundColor(MuseColors.teal)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 8) {
                            Text(title)
                                .font(MuseFont.headline())
                                .foregroundColor(.white)
                                .lineLimit(1)
                            statusPill
                        }
                        Text(subtitle)
                            .font(MuseFont.bodySmall())
                            .foregroundColor(Color(hex: 0xE3F3EE))
                            .lineLimit(1)
                    }
                    Spacer()
                    Button(action: onRefresh) {
                        ZStack {
                            Circle()
                                .fill(MuseColors.yellow)
                                .frame(width: 40, height: 40)
                            Circle()
                                .stroke(MuseColors.ink, lineWidth: 2)
                                .frame(width: 40, height: 40)
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(MuseColors.ink)
                        }
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Segarkan telemetri")
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 18)
            }
        }
    }

    private var statusPillColors: (Color, Color, String) {
        if telemetry.isProbing {
            return (MuseColors.yellowSoft, MuseColors.yellowInk, "Uji")
        } else if telemetry.museOnline == true {
            return (MuseColors.tealBg, MuseColors.tealInk, "Online")
        } else if telemetry.museOnline == false {
            return (MuseColors.pinkSoft, MuseColors.pinkDeep, "Offline")
        } else {
            return (MuseColors.surfaceSand, MuseColors.ink, "Siap")
        }
    }

    private var statusPill: some View {
        let (bg, fg, text) = statusPillColors
        return Text(text)
            .font(MuseFont.label())
            .foregroundColor(fg)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(bg)
            .clipShape(Capsule())
    }
}

struct StatusBadge: View {
    var status: AccountStatus

    private var colors: (Color, Color, Color) {
        switch status {
        case .ACTIVE: return (MuseColors.tealBg, MuseColors.tealInk, MuseColors.teal)
        case .NEW: return (MuseColors.yellowBg, MuseColors.yellowInk, MuseColors.yellow)
        }
    }

    var body: some View {
        let (bg, fg, dot) = colors
        return HStack(spacing: 5) {
            Circle().fill(dot).frame(width: 6, height: 6)
            Text(status.label).font(MuseFont.label()).foregroundColor(fg)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(bg)
        .clipShape(Capsule())
    }
}

struct VmStatePill: View {
    var vmState: String?
    var sessionExpired: Bool

    var body: some View {
        if sessionExpired {
            pill(text: "Sesi Kedaluwarsa", bg: MuseColors.dangerRed.opacity(0.14), fg: MuseColors.dangerInk, dot: MuseColors.dangerRed)
        } else if let state = vmState?.trimmingCharacters(in: .whitespaces).lowercased(), !state.isEmpty {
            let (bg, fg, dot) = colors(for: state)
            pill(text: "VM \(state)", bg: bg, fg: fg, dot: dot)
        }
    }

    private func colors(for state: String) -> (Color, Color, Color) {
        switch state {
        case "live", "running", "active": return (MuseColors.tealBg, MuseColors.tealInk, MuseColors.teal)
        case "sleeping", "sleep", "idle", "paused": return (MuseColors.surfaceSand, MuseColors.ink, MuseColors.textMuted)
        case "error", "failed", "dead": return (MuseColors.dangerRed.opacity(0.14), MuseColors.dangerInk, MuseColors.dangerRed)
        default: return (MuseColors.yellowBg, MuseColors.yellowInk, MuseColors.yellow)
        }
    }

    private func pill(text: String, bg: Color, fg: Color, dot: Color) -> some View {
        HStack(spacing: 5) {
            Circle().fill(dot).frame(width: 6, height: 6)
            Text(text).font(MuseFont.label()).foregroundColor(fg)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(bg)
        .clipShape(Capsule())
    }
}

struct CompactTagPill: View {
    var text: String
    var bg: Color
    var fg: Color

    var body: some View {
        Text(text)
            .font(MuseFont.label())
            .foregroundColor(fg)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(bg)
            .clipShape(Capsule())
    }
}

struct HeaderMetaPill: View {
    var label: String
    var value: String
    var valueBg: Color
    var valueColor: Color

    var body: some View {
        HStack {
            Text(label)
                .font(MuseFont.bodySmall())
                .foregroundColor(MuseColors.textMuted)
                .lineLimit(1)
            Spacer()
            Text(value)
                .font(MuseFont.label())
                .foregroundColor(valueColor)
                .padding(.horizontal, 9)
                .padding(.vertical, 3)
                .background(valueBg)
                .clipShape(Capsule())
        }
        .padding(.leading, 12)
        .padding(.trailing, 6)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .background(MuseColors.surfaceWhite)
        .clipShape(Capsule())
        .overlay(Capsule().stroke(MuseColors.borderSubtle, lineWidth: 1))
    }
}

struct QuotaBarRow: View {
    var title: String
    var valueText: String
    var percent: Int
    var barColor: Color

    var body: some View {
        VStack(spacing: 4) {
            HStack {
                Text(title).font(.system(size: 11, weight: .bold)).foregroundColor(MuseColors.ink)
                Spacer()
                Text(valueText).font(.system(size: 11, weight: .bold)).foregroundColor(MuseColors.textSecondary).lineLimit(1)
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(MuseColors.surfaceWhite)
                    Capsule()
                        .fill(barColor)
                        .frame(width: max(0, proxy.size.width * CGFloat(min(100, max(0, percent))) / 100))
                }
            }
            .frame(height: 6)
        }
    }
}

struct AccountUsageQuotaSection: View {
    var quota: MuseUsageQuota

    private func weeklyRightText(weekly: Int) -> String {
        var right = "\(weekly)% used"
        if !quota.weeklyResetText.isEmpty { right += " • Reset \(quota.weeklyResetText)" }
        return right
    }

    private func additionalRightText() -> String {
        var right = ""
        if let extra = quota.additionalUsedPercent { right += "\(extra)% used" }
        if !quota.additionalLeftText.isEmpty {
            if !right.isEmpty { right += " • " }
            right += quota.additionalLeftText
        }
        return right
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                HStack(spacing: 6) {
                    Text("Kuota Token").font(MuseFont.label()).foregroundColor(MuseColors.tealInk)
                    if !quota.planName.isEmpty {
                        CompactTagPill(text: quota.planName, bg: MuseColors.yellowSoft, fg: MuseColors.yellowInk)
                    }
                }
                Spacer()
                if !quota.syncedAtText.isEmpty {
                    Text("Sync \(quota.syncedAtText)").font(.system(size: 10, weight: .bold)).foregroundColor(MuseColors.textMuted)
                }
            }
            if let weekly = quota.weeklyUsedPercent {
                QuotaBarRow(title: "Weekly", valueText: weeklyRightText(weekly: weekly), percent: weekly, barColor: weekly >= 90 ? MuseColors.dangerRed : weekly >= 70 ? MuseColors.yellow : MuseColors.teal)
            }
            if quota.additionalUsedPercent != nil || !quota.additionalLeftText.isEmpty {
                let title = quota.additionalPermanent ? "Additional • Permanen" : "Additional"
                QuotaBarRow(title: title, valueText: additionalRightText(), percent: quota.additionalUsedPercent ?? 0, barColor: MuseColors.lavenderDeep)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(MuseColors.tealBg.opacity(0.55))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(MuseColors.borderSubtle, lineWidth: 1))
    }
}
