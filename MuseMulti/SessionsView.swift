import SwiftUI

struct SessionsView: View {
    @EnvironmentObject private var state: AppState
    var onReset: (MuseAccount) -> Void

    private var warmAccounts: [MuseAccount] { state.accounts.filter { state.warmAccountIds.contains($0.id) } }
    private var cookieAccounts: [MuseAccount] { state.accounts.filter { state.cookieAccountIds.contains($0.id) } }

    var body: some View {
        MonitorHeaderBlock(
            eyebrow: "MUSE MULTI • RUNTIME",
            title: "Sesi & Memori",
            subtitle: "Kelola tab aktif di RAM & cookie login",
            telemetry: state.telemetry,
            onRefresh: { state.refreshTelemetry(probeNetwork: true, checkCookies: true) }
        )
        BentoCard(containerColor: MuseColors.lavenderBg, borderColor: MuseColors.lavenderSoft, shadowRadius: 0) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    HStack(spacing: 8) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 10)
                                .fill(Color.white.opacity(0.85))
                                .frame(width: 34, height: 34)
                            Image(systemName: "memorychip")
                                .font(.system(size: 18))
                                .foregroundColor(MuseColors.lavenderDeep)
                        }
                        VStack(alignment: .leading) {
                            Text("Tab Aktif di RAM").font(MuseFont.titleSmall()).foregroundColor(MuseColors.ink)
                            Text("\(warmAccounts.count) WebView terbuka • Heap \(state.telemetry.appHeapUsedMb)/\(state.telemetry.appHeapMaxMb) MB")
                                .font(MuseFont.bodySmall())
                                .foregroundColor(MuseColors.textSecondary)
                        }
                    }
                    Spacer()
                    if !warmAccounts.isEmpty {
                        Button(action: { state.closeAllWarmTabs() }) {
                            HStack(spacing: 4) {
                                Image(systemName: "paintbrush").font(.system(size: 14))
                                Text("Bebaskan").font(MuseFont.label())
                            }
                            .foregroundColor(MuseColors.ink)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(MuseColors.yellow)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(MuseColors.ink, lineWidth: 1.5))
                            .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                Text("Menutup tab RAM melepaskan memori WebView tanpa menghapus cookie login akun.")
                    .font(MuseFont.bodySmall())
                    .foregroundColor(MuseColors.lavenderDeep)
            }
            .padding(16)
        }
        if warmAccounts.isEmpty {
            BentoCard(containerColor: MuseColors.surfaceWhite, shadowRadius: 0) {
                Text("Belum ada tab WebView yang sedang aktif di RAM.")
                    .font(MuseFont.body())
                    .foregroundColor(MuseColors.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
            }
        } else {
            ForEach(warmAccounts) { account in
                BentoCard(containerColor: MuseColors.surfaceWhite, borderColor: account.accentColor, borderWidth: 1.5, cornerRadius: 22, shadowRadius: 0) {
                    HStack(spacing: 10) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 12)
                                .fill(account.accentColor.opacity(0.16))
                                .frame(width: 38, height: 38)
                            Text(account.initials)
                                .font(MuseFont.titleSmall())
                                .foregroundColor(account.accentColor)
                        }
                        VStack(alignment: .leading) {
                            Text(account.label).font(MuseFont.titleSmall()).foregroundColor(MuseColors.ink).lineLimit(1)
                            Text("Warm di RAM • \(formatCompactDuration(account.totalSessionSeconds))")
                                .font(MuseFont.bodySmall())
                                .foregroundColor(MuseColors.tealInk)
                                .lineLimit(1)
                        }
                        Spacer()
                        Button(action: { state.openAccount(account) }) {
                            ZStack {
                                Circle().fill(MuseColors.teal).frame(width: 34, height: 34)
                                Image(systemName: "arrow.up.forward.app").font(.system(size: 16)).foregroundColor(.white)
                            }
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Buka \(account.label)")
                        Button(action: { state.closeWarmTab(account) }) {
                            ZStack {
                                Circle().fill(MuseColors.pinkBg).frame(width: 34, height: 34)
                                Circle().stroke(MuseColors.pinkSoft, lineWidth: 1).frame(width: 34, height: 34)
                                Image(systemName: "xmark").font(.system(size: 16)).foregroundColor(MuseColors.pinkDeep)
                            }
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Tutup tab RAM \(account.label)")
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                }
            }
        }
        HStack {
            Text("Cookie Login Tersimpan").font(MuseFont.title()).foregroundColor(MuseColors.ink)
            Spacer()
            Text("\(cookieAccounts.count)/\(state.accounts.count) profil")
                .font(MuseFont.label())
                .foregroundColor(MuseColors.tealInk)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(MuseColors.tealBg)
                .clipShape(Capsule())
        }
        .padding(.top, 4)
        if cookieAccounts.isEmpty {
            BentoCard(containerColor: MuseColors.tealBg, borderColor: MuseColors.tealSoft, cornerRadius: 22, shadowRadius: 0) {
                HStack(spacing: 10) {
                    Image(systemName: "lock.fill").font(.system(size: 18)).foregroundColor(MuseColors.tealInk)
                    Text("Belum ada profil yang menyimpan cookie login muse.ai.")
                        .font(MuseFont.bodySmall())
                        .foregroundColor(MuseColors.tealInk)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
            }
        } else {
            ForEach(cookieAccounts) { account in
                BentoCard(containerColor: MuseColors.surfaceWhite, cornerRadius: 22, shadowRadius: 0) {
                    HStack(spacing: 10) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 12)
                                .fill(MuseColors.tealBg)
                                .frame(width: 38, height: 38)
                            Image(systemName: "lock.fill").font(.system(size: 18)).foregroundColor(MuseColors.tealInk)
                        }
                        VStack(alignment: .leading) {
                            Text(account.label).font(MuseFont.titleSmall()).foregroundColor(MuseColors.ink).lineLimit(1)
                            Text("\(account.openCount)x dibuka • \(account.lastOpenedText)")
                                .font(MuseFont.bodySmall())
                                .foregroundColor(MuseColors.textSecondary)
                                .lineLimit(1)
                        }
                        Spacer()
                        Button(action: { onReset(account) }) {
                            HStack(spacing: 4) {
                                Image(systemName: "arrow.clockwise").font(.system(size: 14))
                                Text("Reset").font(MuseFont.label())
                            }
                            .foregroundColor(MuseColors.orangeInk)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(MuseColors.orangeBg)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(MuseColors.orangeSoft, lineWidth: 1))
                            .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                }
            }
        }
        BentoCard(containerColor: MuseColors.tealBg, borderColor: MuseColors.tealSoft, cornerRadius: 22, shadowRadius: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text(state.telemetry.multiProfileSupported ? "WKWebsiteDataStore Multi-Profile Aktif" : "Mode WebView Fallback")
                    .font(MuseFont.labelLarge())
                    .foregroundColor(MuseColors.tealInk)
                Text("Engine WebView \(state.telemetry.webViewVersion) • Total data profil \(formatBytes(state.telemetry.profileStorageBytes))")
                    .font(MuseFont.bodySmall())
                    .foregroundColor(MuseColors.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
        }
    }
}
