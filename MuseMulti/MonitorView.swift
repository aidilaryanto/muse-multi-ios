import SwiftUI

struct MonitorView: View {
    @EnvironmentObject private var state: AppState

    private var activeCount: Int { state.accounts.filter { $0.status == .ACTIVE }.count }
    private var newCount: Int { state.accounts.filter { $0.status == .NEW }.count }
    private var totalOpens: Int { state.accounts.reduce(0) { $0 + $1.openCount } }
    private var totalDurationSeconds: Int64 { state.accounts.reduce(0) { $0 + $1.totalSessionSeconds } }

    var body: some View {
        MonitorHeaderBlock(
            eyebrow: "MUSE MULTI • TELEMETRY",
            title: "System Monitor",
            subtitle: "Statistik sesi, RAM, storage & probe",
            telemetry: state.telemetry,
            onRefresh: { state.refreshTelemetry(probeNetwork: true, checkCookies: true) }
        )
        MonitorMetaStrip()
        HeroSessionSummaryCard(
            totalAccounts: state.accounts.count,
            activeCount: activeCount,
            newCount: newCount,
            totalOpens: totalOpens,
            totalDurationSeconds: totalDurationSeconds,
            cookieCount: state.telemetry.cookieProfileCount
        )
        AccountOpsSummaryCard()
        HeroActivityCard()
        TelemetryKpiGrid()
        AccountQuotaSummaryCard()
    }
}

struct MonitorMetaStrip: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                HeaderMetaPill(label: "Profil", value: "\(state.accounts.count) Akun", valueBg: MuseColors.surfaceSand, valueColor: MuseColors.ink)
                HeaderMetaPill(label: "Cookie", value: "\(state.telemetry.cookieProfileCount)/\(state.accounts.count) Login", valueBg: MuseColors.lavenderSoft, valueColor: MuseColors.lavenderDeep)
            }
            HStack(spacing: 8) {
                HeaderMetaPill(label: "Tab RAM", value: "\(state.telemetry.warmWebViewCount) Warm", valueBg: MuseColors.tealBg, valueColor: MuseColors.tealInk)
                let probeValue: String = {
                    if state.telemetry.isProbing { return "Sync..." }
                    if state.telemetry.museOnline == true { return "\(state.telemetry.museLatencyMs ?? 0) ms" }
                    if state.telemetry.museOnline == false { return "Offline" }
                    return "-- ms"
                }()
                HeaderMetaPill(
                    label: "muse.ai",
                    value: probeValue,
                    valueBg: state.telemetry.museOnline == false ? MuseColors.pinkSoft : MuseColors.yellowBg,
                    valueColor: state.telemetry.museOnline == false ? MuseColors.pinkDeep : MuseColors.yellowInk
                )
            }
        }
    }
}

struct HeroSessionSummaryCard: View {
    var totalAccounts: Int
    var activeCount: Int
    var newCount: Int
    var totalOpens: Int
    var totalDurationSeconds: Int64
    var cookieCount: Int

    private var activeRatio: CGFloat {
        totalAccounts > 0 ? CGFloat(activeCount) / CGFloat(totalAccounts) : 0
    }

    var body: some View {
        BentoCard(containerColor: MuseColors.yellowBg, borderColor: MuseColors.yellowSoft, cornerRadius: 28, shadowRadius: 0) {
            ZStack(alignment: .topTrailing) {
                Circle()
                    .fill(MuseColors.yellowSoft.opacity(0.72))
                    .frame(width: 135, height: 135)
                    .offset(x: 34, y: -42)
                VStack(spacing: 14) {
                    HStack {
                        Text("Ringkasan Sesi Profil").font(MuseFont.titleSmall()).foregroundColor(MuseColors.ink)
                        Spacer()
                        Text("\(activeCount) Aktif • \(newCount) Baru")
                            .font(MuseFont.label())
                            .foregroundColor(MuseColors.canvasBg)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(MuseColors.ink)
                            .clipShape(Capsule())
                    }
                    HStack(spacing: 16) {
                        ZStack {
                            DonutView(ratio: activeRatio)
                                .frame(width: 90, height: 90)
                            VStack(spacing: 0) {
                                Text("\(Int(activeRatio * 100))%")
                                    .font(.system(size: 20, weight: .heavy))
                                    .foregroundColor(MuseColors.ink)
                                Text("AKTIF")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundColor(MuseColors.textSecondary)
                            }
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text("TOTAL PROFIL TERISOLASI")
                                .font(.system(size: 10, weight: .bold))
                                .tracking(0.5)
                                .foregroundColor(MuseColors.yellowInk)
                            HStack(alignment: .bottom, spacing: 6) {
                                Text("\(totalAccounts)")
                                    .font(.system(size: 36, weight: .heavy))
                                    .foregroundColor(MuseColors.ink)
                                Text("Akun Muse")
                                    .font(MuseFont.titleSmall())
                                    .foregroundColor(MuseColors.textSecondary)
                                    .padding(.bottom, 5)
                            }
                            Text("Isolasi penuh cookie, storage & cache per profil")
                                .font(MuseFont.bodySmall())
                                .foregroundColor(MuseColors.textSecondary)
                                .lineLimit(2)
                        }
                    }
                    HStack(spacing: 8) {
                        HeroMiniPillCard(label: "Dibuka", value: "\(totalOpens)x", containerColor: MuseColors.pinkBg, borderColor: MuseColors.pinkSoft, valueColor: MuseColors.pinkDeep)
                        HeroMiniPillCard(label: "Durasi", value: formatCompactDuration(totalDurationSeconds), containerColor: MuseColors.tealBg, borderColor: MuseColors.tealSoft, valueColor: MuseColors.tealInk)
                        HeroMiniPillCard(label: "Login", value: "\(cookieCount)/\(totalAccounts)", containerColor: MuseColors.lavenderBg, borderColor: MuseColors.lavenderSoft, valueColor: MuseColors.lavenderDeep)
                    }
                }
                .padding(18)
            }
            .clipShape(RoundedRectangle(cornerRadius: 28))
        }
    }
}

struct DonutView: View {
    var ratio: CGFloat

    var body: some View {
        Canvas { context, size in
            let strokeWidth: CGFloat = 10
            let diameter = min(size.width, size.height) - strokeWidth
            let rect = CGRect(x: (size.width - diameter) / 2, y: (size.height - diameter) / 2, width: diameter, height: diameter)
            var background = Path()
            background.addArc(center: CGPoint(x: size.width / 2, y: size.height / 2), radius: diameter / 2, startAngle: .degrees(135), endAngle: .degrees(135 + 270), clockwise: false)
            context.stroke(background, with: .color(.white.opacity(0.75)), style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round))
            if ratio > 0 {
                var foreground = Path()
                foreground.addArc(center: CGPoint(x: size.width / 2, y: size.height / 2), radius: diameter / 2, startAngle: .degrees(135), endAngle: .degrees(135 + 270 * Double(ratio)), clockwise: false)
                context.stroke(foreground, with: .color(MuseColors.teal), style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round))
            }
            _ = rect
        }
    }
}

struct HeroMiniPillCard: View {
    var label: String
    var value: String
    var containerColor: Color
    var borderColor: Color
    var valueColor: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.system(size: 10, weight: .bold)).foregroundColor(MuseColors.textSecondary)
            Text(value).font(MuseFont.titleSmall()).foregroundColor(valueColor).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(containerColor)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(borderColor, lineWidth: 1))
    }
}

struct HeroActivityCard: View {
    @EnvironmentObject private var state: AppState

    private var weekTotal: Int { state.dailyActivity.reduce(0) { $0 + $1.count } }

    var body: some View {
        BentoCard(containerColor: MuseColors.teal, borderColor: MuseColors.tealDeep, cornerRadius: 28, shadowRadius: 0) {
            VStack(spacing: 14) {
                HStack {
                    VStack(alignment: .leading) {
                        Text("Aktivitas Sesi 7 Hari").font(MuseFont.title()).foregroundColor(.white)
                        Text("Distribusi pembukaan profil & tren harian").font(MuseFont.bodySmall()).foregroundColor(Color(hex: 0xD5EFE7))
                    }
                    Spacer()
                    Text("\(weekTotal) sesi")
                        .font(MuseFont.label())
                        .foregroundColor(MuseColors.yellowInk)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(MuseColors.yellowSoft)
                        .clipShape(Capsule())
                }
                VStack(spacing: 8) {
                    GeometryReader { proxy in
                        HStack(spacing: 2) {
                            if state.accounts.isEmpty {
                                MuseColors.tealSoft.opacity(0.4)
                            } else {
                                ForEach(state.accounts) { account in
                                    account.accentColor
                                        .opacity(account.status == .ACTIVE ? 1 : 0.55)
                                        .frame(width: max(2, proxy.size.width * CGFloat(max(1, account.openCount)) / CGFloat(max(1, state.accounts.reduce(0) { $0 + max(1, $1.openCount) }))))
                                }
                            }
                        }
                    }
                    .frame(height: 10)
                    .background(MuseColors.tealDeep)
                    .clipShape(Capsule())
                    if !state.accounts.isEmpty {
                        FlowLayout(spacing: 8) {
                            ForEach(state.accounts.prefix(6)) { account in
                                HStack(spacing: 5) {
                                    Circle().fill(account.accentColor).frame(width: 7, height: 7)
                                    Text("\(account.label) (\(account.openCount)x)")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundColor(.white)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Color.white.opacity(0.14))
                                .clipShape(Capsule())
                            }
                        }
                    }
                }
                ActivitySparklineBars(dailyActivity: state.dailyActivity)
            }
            .padding(18)
        }
    }
}

struct ActivitySparklineBars: View {
    var dailyActivity: [DailyActivityPoint]

    private var maxCount: Int { max(1, dailyActivity.map { $0.count }.max() ?? 1) }
    private let palette: [Color] = [MuseColors.pink, MuseColors.yellow, MuseColors.lavenderDeep, MuseColors.orange, MuseColors.teal, MuseColors.pink, MuseColors.tealDeep]

    var body: some View {
        HStack(alignment: .bottom, spacing: 6) {
            ForEach(Array(dailyActivity.enumerated()), id: \.offset) { index, point in
                let isToday = index == dailyActivity.count - 1
                let fraction: CGFloat = point.count == 0 ? 0.12 : CGFloat(min(1, max(0.22, Float(point.count) / Float(maxCount))))
                let barColor: Color = point.count == 0 ? MuseColors.surfaceSand : (isToday ? MuseColors.teal : palette[index % palette.count])
                VStack(spacing: 4) {
                    Text(point.count > 0 ? "\(point.count)" : "·")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(point.count > 0 ? MuseColors.ink : MuseColors.textMuted)
                    ZStack(alignment: .bottom) {
                        Color.clear.frame(height: 38)
                        RoundedRectangle(cornerRadius: 6)
                            .fill(barColor)
                            .frame(width: 22, height: 38 * fraction)
                    }
                    Text(point.dayLabel)
                        .font(.system(size: 10, weight: isToday ? .heavy : .semibold))
                        .foregroundColor(isToday ? MuseColors.tealInk : MuseColors.textSecondary)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 12)
        .background(MuseColors.surfaceWhite)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(MuseColors.borderSubtle, lineWidth: 1))
    }
}

struct TelemetryKpiGrid: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                let heapRatio = CGFloat(min(1, max(0.06, Float(state.telemetry.appHeapUsedMb) / Float(max(1, state.telemetry.appHeapMaxMb)))))
                TelemetryTile(
                    icon: "memorychip",
                    title: "MEMORI & HEAP",
                    mainValue: "\(state.telemetry.appHeapUsedMb)/\(state.telemetry.appHeapMaxMb) MB",
                    subValue: String(format: "RAM %.1f/%.1f GB (%d%%)", state.telemetry.deviceRamUsedGb, state.telemetry.deviceRamTotalGb, state.telemetry.deviceRamPercent),
                    containerColor: MuseColors.pinkBg,
                    borderColor: MuseColors.pinkSoft,
                    accentColor: MuseColors.pinkDeep,
                    barColor: MuseColors.pink,
                    progress: heapRatio
                )
                let storageRatio = CGFloat(min(1, max(0.08, Float(state.telemetry.profileStorageBytes) / (256 * 1024 * 1024))))
                TelemetryTile(
                    icon: "internaldrive",
                    title: "DATA PROFIL",
                    mainValue: formatBytes(state.telemetry.profileStorageBytes),
                    subValue: String(format: "Bebas %.1f GB", state.telemetry.deviceFreeGb),
                    containerColor: MuseColors.tealBg,
                    borderColor: MuseColors.tealSoft,
                    accentColor: MuseColors.tealInk,
                    barColor: MuseColors.teal,
                    progress: storageRatio
                )
            }
            HStack(spacing: 10) {
                let shortVersion = state.telemetry.webViewVersion
                TelemetryTile(
                    icon: "globe",
                    title: "ENGINE WEBVIEW",
                    mainValue: shortVersion,
                    subValue: state.telemetry.multiProfileSupported
                        ? "Multi-Profile • \(state.telemetry.warmWebViewCount) RAM"
                        : "Fallback Mode",
                    containerColor: MuseColors.lavenderBg,
                    borderColor: MuseColors.lavenderSoft,
                    accentColor: MuseColors.lavenderDeep,
                    barColor: MuseColors.lavenderDeep,
                    progress: state.telemetry.multiProfileSupported ? 1 : 0.4
                )
                let probe: (String, Color, Color, Color, Color, CGFloat, String) = {
                    if state.telemetry.isProbing {
                        return ("Menguji...", MuseColors.yellowBg, MuseColors.yellowSoft, MuseColors.yellowInk, MuseColors.yellow, 0.5, "TLS / HEAD check...")
                    }
                    if state.telemetry.museOnline == true {
                        let ms = state.telemetry.museLatencyMs ?? 0
                        return ("\(ms) ms", MuseColors.orangeBg, MuseColors.orangeSoft, MuseColors.orangeInk, MuseColors.orange, CGFloat(min(1, max(0.25, 1 - Float(ms) / 1500))), "HTTPS \(state.telemetry.museHttpStatus ?? 200) • Ketuk uji")
                    }
                    if state.telemetry.museOnline == false {
                        return ("Offline", MuseColors.pinkBg, MuseColors.pinkSoft, MuseColors.dangerInk, MuseColors.dangerRed, 0.18, "Gagal • Ketuk ulang")
                    }
                    return ("-- ms", MuseColors.surfaceWhite, MuseColors.borderSubtle, MuseColors.textSecondary, MuseColors.teal, 0.12, "Ketuk untuk uji")
                }()
                TelemetryTile(
                    icon: "network",
                    title: "PROBE MUSE.AI",
                    mainValue: probe.0,
                    subValue: probe.6,
                    containerColor: probe.1,
                    borderColor: probe.2,
                    accentColor: probe.3,
                    barColor: probe.4,
                    progress: probe.5,
                    onClick: { state.refreshTelemetry(probeNetwork: true, checkCookies: true) }
                )
            }
        }
    }
}

struct TelemetryTile: View {
    var icon: String
    var title: String
    var mainValue: String
    var subValue: String
    var containerColor: Color
    var borderColor: Color
    var accentColor: Color
    var barColor: Color
    var progress: CGFloat
    var onClick: (() -> Void)?

    var body: some View {
        BentoCard(containerColor: containerColor, borderColor: borderColor, cornerRadius: 22, shadowRadius: 0) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(title)
                        .font(.system(size: 10, weight: .bold))
                        .tracking(0.5)
                        .foregroundColor(accentColor)
                        .lineLimit(1)
                    Spacer()
                    ZStack {
                        RoundedRectangle(cornerRadius: 9)
                            .fill(Color.white.opacity(0.85))
                            .frame(width: 26, height: 26)
                        Image(systemName: icon)
                            .font(.system(size: 15))
                            .foregroundColor(accentColor)
                    }
                }
                Text(mainValue)
                    .font(.system(size: 18, weight: .heavy))
                    .foregroundColor(MuseColors.ink)
                    .lineLimit(1)
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.78))
                        Capsule().fill(barColor).frame(width: proxy.size.width * min(1, max(0, progress)))
                    }
                }
                .frame(height: 6)
                Text(subValue)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(MuseColors.textSecondary)
                    .lineLimit(2)
            }
            .padding(14)
        }
        .frame(maxWidth: .infinity)
        .contentShape(RoundedRectangle(cornerRadius: 22))
        .onTapGesture { onClick?() }
    }
}

struct AccountOpsSummaryCard: View {
    @EnvironmentObject private var state: AppState

    private var liveCount: Int {
        state.accounts.filter { ["live", "running", "active"].contains($0.vmState?.trimmingCharacters(in: .whitespaces).lowercased() ?? "") }.count
    }
    private var expiredCount: Int { state.accounts.filter { $0.sessionExpired }.count }
    private var totalUnread: Int { state.accounts.reduce(0) { $0 + $1.unreadCount } }
    private var totalApprovals: Int { state.accounts.reduce(0) { $0 + $1.pendingApprovalsCount } }
    private var accountsWithTasks: [MuseAccount] { state.accounts.filter { !$0.scheduledTasks.isEmpty } }

    var body: some View {
        BentoCard(containerColor: MuseColors.surfaceWhite, shadowRadius: 0) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("MUSE OPS • STATUS AKUN")
                            .font(MuseFont.label())
                            .tracking(0.6)
                            .foregroundColor(MuseColors.tealInk)
                        Text("VM, pesan masuk & approval")
                            .font(MuseFont.title())
                            .foregroundColor(MuseColors.ink)
                    }
                    Spacer()
                    if expiredCount > 0 {
                        Text("\(expiredCount) expired")
                            .font(MuseFont.label())
                            .foregroundColor(MuseColors.dangerInk)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(MuseColors.dangerRed.opacity(0.14))
                            .clipShape(Capsule())
                    }
                }
                HStack(spacing: 8) {
                    HeaderMetaPill(label: "VM Live", value: "\(liveCount)/\(state.accounts.count)", valueBg: MuseColors.tealBg, valueColor: MuseColors.tealInk)
                    HeaderMetaPill(label: "Unread", value: "\(totalUnread)", valueBg: totalUnread > 0 ? MuseColors.pinkSoft : MuseColors.surfaceSand, valueColor: totalUnread > 0 ? MuseColors.pinkDeep : MuseColors.ink)
                    HeaderMetaPill(label: "Approval", value: "\(totalApprovals)", valueBg: totalApprovals > 0 ? MuseColors.yellowBg : MuseColors.surfaceSand, valueColor: totalApprovals > 0 ? MuseColors.yellowInk : MuseColors.ink)
                }
                Text("JADWAL TUGAS TERKIRIM")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.5)
                    .foregroundColor(MuseColors.textMuted)
                if accountsWithTasks.isEmpty {
                    Text("Belum ada tugas terjadwal terdeteksi dari akun Muse.")
                        .font(MuseFont.bodySmall())
                        .foregroundColor(MuseColors.textSecondary)
                } else {
                    ForEach(accountsWithTasks) { account in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 6) {
                                Circle().fill(account.accentColor).frame(width: 8, height: 8)
                                Text(account.label).font(MuseFont.labelLarge()).foregroundColor(MuseColors.ink).lineLimit(1)
                                Text("\(account.scheduledTasks.count)")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(MuseColors.tealInk)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(MuseColors.tealBg)
                                    .clipShape(Capsule())
                            }
                            ForEach(account.scheduledTasks, id: \.self) { task in
                                HStack(spacing: 6) {
                                    Circle().fill(MuseColors.textMuted).frame(width: 4, height: 4)
                                    Text(task).font(.system(size: 11, weight: .medium)).foregroundColor(MuseColors.textSecondary).lineLimit(2)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(MuseColors.canvasBg.opacity(0.7))
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    }
                }
            }
            .padding(16)
        }
    }
}

struct AccountQuotaSummaryCard: View {
    @EnvironmentObject private var state: AppState

    private var syncedAccounts: [MuseAccount] { state.accounts.filter { $0.usageQuota != nil } }

    var body: some View {
        BentoCard(containerColor: MuseColors.surfaceWhite, shadowRadius: 0) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("KUOTA TOKEN MUSE.AI")
                            .font(MuseFont.label())
                            .tracking(0.6)
                            .foregroundColor(MuseColors.tealInk)
                        Text("Weekly & Additional Tokens")
                            .font(MuseFont.title())
                            .foregroundColor(MuseColors.ink)
                    }
                    Spacer()
                    Text("\(syncedAccounts.count)/\(state.accounts.count) sync")
                        .font(MuseFont.label())
                        .foregroundColor(MuseColors.tealInk)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(MuseColors.tealBg)
                        .clipShape(Capsule())
                }
                if syncedAccounts.isEmpty {
                    Text("Belum ada kuota tersinkron. Buka akun yang sudah login di muse.ai — kuota Weekly & Additional tokens akan terbaca otomatis di latar belakang.")
                        .font(MuseFont.bodySmall())
                        .foregroundColor(MuseColors.textSecondary)
                } else {
                    ForEach(syncedAccounts) { account in
                        if let quota = account.usageQuota {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(account.label).font(MuseFont.labelLarge()).foregroundColor(MuseColors.ink).lineLimit(1)
                                    Spacer()
                                    Text(quota.planName.isEmpty ? "Muse" : quota.planName)
                                        .font(MuseFont.label())
                                        .foregroundColor(MuseColors.tealInk)
                                }
                                let weeklySummary: String = {
                                    if let pct = quota.weeklyUsedPercent {
                                        let reset = quota.weeklyResetText.isEmpty ? "" : " (reset \(quota.weeklyResetText))"
                                        return "Weekly: \(pct)% used\(reset)"
                                    }
                                    return "Weekly: -"
                                }()
                                let extraSummary: String = {
                                    var text = "Extra: "
                                    if let extra = quota.additionalUsedPercent {
                                        text += "\(extra)% used"
                                    } else {
                                        text += "-"
                                    }
                                    if !quota.additionalLeftText.isEmpty { text += " • \(quota.additionalLeftText)" }
                                    return text
                                }()
                                Text("\(weeklySummary)  |  \(extraSummary)")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(MuseColors.textSecondary)
                                    .lineLimit(2)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(MuseColors.canvasBg.opacity(0.7))
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                        }
                    }
                }
            }
            .padding(16)
        }
    }
}
