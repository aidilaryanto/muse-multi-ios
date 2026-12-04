import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var state: AppState
    @State private var renamingAccount: MuseAccount?
    @State private var resettingAccount: MuseAccount?
    @State private var deletingAccount: MuseAccount?
    @State private var renameText = ""

    var body: some View {
        ZStack(alignment: .bottom) {
            MuseColors.canvasBg.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 12) {
                    switch state.selectedTab {
                    case .ACCOUNTS:
                        AccountsPageView(
                            onRename: { renamingAccount = $0; renameText = $0.label },
                            onReset: { resettingAccount = $0 },
                            onDelete: { deletingAccount = $0 }
                        )
                    case .MONITOR:
                        MonitorView()
                    case .SESSIONS:
                        SessionsView(onReset: { resettingAccount = $0 })
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 112)
            }
            bottomBar
        }
        .sheet(isPresented: $state.showAddSheet) {
            AddAccountSheet()
                .environmentObject(state)
        }
        .alert("Ubah Nama Profil", isPresented: Binding(
            get: { renamingAccount != nil },
            set: { if !$0 { renamingAccount = nil } }
        )) {
            TextField("Label Akun", text: $renameText)
            Button("Simpan") {
                if let target = renamingAccount, !renameText.trimmingCharacters(in: .whitespaces).isEmpty {
                    state.renameAccount(target, newLabel: renameText.trimmingCharacters(in: .whitespaces))
                }
                renamingAccount = nil
            }
            Button("Batal", role: .cancel) { renamingAccount = nil }
        }
        .alert("Reset Sesi Akun?", isPresented: Binding(
            get: { resettingAccount != nil },
            set: { if !$0 { resettingAccount = nil } }
        )) {
            Button("Reset Sesi", role: .destructive) {
                if let target = resettingAccount { state.resetAccountSession(target) }
                resettingAccount = nil
            }
            Button("Batal", role: .cancel) { resettingAccount = nil }
        } message: {
            if let target = resettingAccount {
                Text("Cookie dan penyimpanan lokal untuk \"\(target.label)\" akan dibersihkan. Anda perlu login ulang ke muse.ai pada profil ini.")
            }
        }
        .alert("Hapus Profil Akun?", isPresented: Binding(
            get: { deletingAccount != nil },
            set: { if !$0 { deletingAccount = nil } }
        )) {
            Button("Hapus", role: .destructive) {
                if let target = deletingAccount { state.deleteAccount(target) }
                deletingAccount = nil
            }
            Button("Batal", role: .cancel) { deletingAccount = nil }
        } message: {
            if let target = deletingAccount {
                Text("Profil \"\(target.label)\" beserta seluruh data sesinya akan dihapus permanen dari perangkat ini.")
            }
        }
        .onAppear { state.startTelemetryLoop() }
        .onDisappear { state.stopTelemetryLoop() }
    }

    private var bottomBar: some View {
        HStack(spacing: 10) {
            MobileFloatingNavDock()
            if state.selectedTab == .ACCOUNTS {
                Button(action: { state.showAddSheet = true }) {
                    HStack(spacing: 5) {
                        Image(systemName: "plus").font(.system(size: 18, weight: .bold))
                        Text("Tambah").font(MuseFont.labelLarge()).foregroundColor(MuseColors.ink)
                    }
                    .frame(height: 54)
                    .padding(.horizontal, 16)
                    .background(MuseColors.yellow)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(MuseColors.ink, lineWidth: 2))
                    .shadow(color: .black.opacity(0.15), radius: 4, x: 0, y: 2)
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Tambah Akun")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            LinearGradient(
                colors: [.clear, MuseColors.canvasBg.opacity(0.88), MuseColors.canvasBg],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }
}

struct MobileFloatingNavDock: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        HStack(spacing: 3) {
            ForEach(HomeTab.allCases, id: \.self) { tab in
                let selected = tab == state.selectedTab
                let badge: String? = {
                    switch tab {
                    case .ACCOUNTS: return "\(state.accounts.count)"
                    case .MONITOR:
                        if let online = state.telemetry.museOnline { return online ? "OK" : "!" }
                        return nil
                    case .SESSIONS: return state.warmAccountIds.isEmpty ? nil : "\(state.warmAccountIds.count)"
                    }
                }()
                Button(action: { state.selectedTab = tab }) {
                    VStack(spacing: 2) {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: iconName(for: tab))
                                .font(.system(size: 18))
                                .foregroundColor(selected ? MuseColors.ink : MuseColors.dockUnselected)
                            if let badge = badge {
                                Text(badge)
                                    .font(.system(size: 8, weight: .heavy))
                                    .foregroundColor(MuseColors.ink)
                                    .padding(.horizontal, 4)
                                    .padding(.vertical, 1)
                                    .background(MuseColors.yellow)
                                    .clipShape(Capsule())
                                    .offset(x: 10, y: -4)
                            }
                        }
                        Text(tab.label)
                            .font(.system(size: 10, weight: selected ? .heavy : .bold))
                            .foregroundColor(selected ? MuseColors.ink : MuseColors.dockUnselected)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(selected ? MuseColors.canvasBg : Color.clear)
                    .clipShape(RoundedRectangle(cornerRadius: 24))
                    .contentShape(RoundedRectangle(cornerRadius: 24))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(5)
        .background(MuseColors.ink)
        .clipShape(RoundedRectangle(cornerRadius: 30))
        .shadow(color: .black.opacity(0.2), radius: 6, x: 0, y: 3)
    }

    private func iconName(for tab: HomeTab) -> String {
        switch tab {
        case .ACCOUNTS: return "person.3.fill"
        case .MONITOR: return "chart.bar.fill"
        case .SESSIONS: return "memorychip"
        }
    }
}

struct AccountsPageView: View {
    @EnvironmentObject private var state: AppState
    var onRename: (MuseAccount) -> Void
    var onReset: (MuseAccount) -> Void
    var onDelete: (MuseAccount) -> Void

    private var activeCount: Int { state.accounts.filter { $0.status == .ACTIVE }.count }
    private var newCount: Int { state.accounts.filter { $0.status == .NEW }.count }
    private var maxOpens: Int { max(1, state.accounts.map { $0.openCount }.max() ?? 1) }
    private var filteredAccounts: [MuseAccount] {
        switch state.selectedFilter {
        case .ALL: return state.accounts
        case .ACTIVE: return state.accounts.filter { $0.status == .ACTIVE }
        case .NEW: return state.accounts.filter { $0.status == .NEW }
        }
    }

    var body: some View {
        MonitorHeaderBlock(
            eyebrow: "MUSE MULTI • CONSOLE",
            title: "Muse Multi",
            subtitle: "Multi-Profile Container • muse.ai",
            telemetry: state.telemetry,
            onRefresh: { state.refreshTelemetry(probeNetwork: true, checkCookies: true) }
        )
        VStack(spacing: 8) {
            HStack {
                Text("Node Profil Akun").font(MuseFont.title()).foregroundColor(MuseColors.ink)
                Spacer()
                Text("\(filteredAccounts.count)/\(state.accounts.count) profil")
                    .font(MuseFont.label())
                    .foregroundColor(MuseColors.tealInk)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(MuseColors.surfaceWhite)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(MuseColors.borderSubtle, lineWidth: 1))
            }
            DarkPillFilterDock()
        }
        if filteredAccounts.isEmpty {
            EmptyAccountsCard(isFiltered: state.selectedFilter != .ALL)
        } else {
            ForEach(filteredAccounts) { account in
                AccountProfileCard(
                    account: account,
                    isWarmInRam: state.warmAccountIds.contains(account.id),
                    hasSavedCookie: state.cookieAccountIds.contains(account.id),
                    maxOpens: maxOpens,
                    onRename: { onRename(account) },
                    onReset: { onReset(account) },
                    onDelete: { onDelete(account) }
                )
            }
        }
    }
}

struct DarkPillFilterDock: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        HStack(spacing: 4) {
            ForEach(AccountFilter.allCases, id: \.self) { filter in
                let selected = filter == state.selectedFilter
                let count: Int = {
                    switch filter {
                    case .ALL: return state.accounts.count
                    case .ACTIVE: return state.accounts.filter { $0.status == .ACTIVE }.count
                    case .NEW: return state.accounts.filter { $0.status == .NEW }.count
                    }
                }()
                Button(action: { state.selectedFilter = filter }) {
                    HStack(spacing: 5) {
                        Text(filter.label)
                            .font(MuseFont.labelLarge())
                            .foregroundColor(selected ? MuseColors.ink : MuseColors.dockUnselectedText)
                        Text("\(count)")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(selected ? MuseColors.ink : Color(hex: 0xF4F0DE))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(selected ? MuseColors.yellow : Color.white.opacity(0.16))
                            .clipShape(Capsule())
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 38)
                    .background(selected ? MuseColors.canvasBg : Color.clear)
                    .clipShape(Capsule())
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(5)
        .background(MuseColors.ink)
        .clipShape(Capsule())
    }
}

struct AccountProfileCard: View {
    @EnvironmentObject private var state: AppState
    var account: MuseAccount
    var isWarmInRam: Bool
    var hasSavedCookie: Bool
    var maxOpens: Int
    var onRename: () -> Void
    var onReset: () -> Void
    var onDelete: () -> Void

    var body: some View {
        BentoCard(
            containerColor: MuseColors.surfaceWhite,
            borderColor: isWarmInRam ? account.accentColor : MuseColors.borderSubtle,
            borderWidth: isWarmInRam ? 1.5 : 1,
            shadowRadius: 0
        ) {
            VStack(spacing: 0) {
                HStack(alignment: .top, spacing: 12) {
                    ZStack(alignment: .topTrailing) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 16)
                                .fill(account.accentColor.opacity(0.16))
                                .frame(width: 48, height: 48)
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(account.accentColor.opacity(0.55), lineWidth: 1.5)
                                .frame(width: 48, height: 48)
                            Text(account.initials)
                                .font(MuseFont.title())
                                .foregroundColor(account.accentColor)
                        }
                        if isWarmInRam {
                            Circle()
                                .fill(MuseColors.teal)
                                .frame(width: 13, height: 13)
                                .overlay(Circle().stroke(MuseColors.surfaceWhite, lineWidth: 2))
                        }
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Text(account.label)
                            .font(.system(size: 17, weight: .heavy))
                            .foregroundColor(MuseColors.ink)
                            .lineLimit(1)
                        if let detected = account.detectedName, !detected.isEmpty {
                            Text("Terdeteksi: \(detected)")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(MuseColors.tealInk)
                                .lineLimit(1)
                        }
                        FlowLayout(spacing: 6) {
                            StatusBadge(status: account.status)
                            if account.unreadCount > 0 {
                                CompactTagPill(text: "✉ \(account.unreadCount) pesan", bg: MuseColors.pinkBg, fg: MuseColors.pinkDeep)
                            }
                            if account.pendingApprovalsCount > 0 {
                                CompactTagPill(text: "\(account.pendingApprovalsCount) approval", bg: MuseColors.yellowBg, fg: MuseColors.yellowInk)
                            }
                            VmStatePill(vmState: account.vmState, sessionExpired: account.sessionExpired)
                            if hasSavedCookie {
                                CompactTagPill(text: "Cookie Tersimpan", bg: MuseColors.lavenderBg, fg: MuseColors.lavenderDeep)
                            }
                            if isWarmInRam {
                                CompactTagPill(text: "RAM Aktif", bg: MuseColors.tealSoft, fg: MuseColors.tealInk)
                            }
                        }
                    }
                    Spacer()
                    Menu {
                        Button("Ubah Nama", action: onRename)
                        Button("Reset Sesi", action: onReset)
                        Button("Hapus Akun", role: .destructive, action: onDelete)
                    } label: {
                        ZStack {
                            Circle().fill(Color.clear).frame(width: 44, height: 44)
                            Image(systemName: "ellipsis")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundColor(MuseColors.textSecondary)
                        }
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Opsi akun \(account.label)")
                }
                .padding(.leading, 15)
                .padding(.trailing, 6)
                .padding(.top, 14)
                .padding(.bottom, 10)

                if let quota = account.usageQuota {
                    AccountUsageQuotaSection(quota: quota)
                        .padding(.horizontal, 12)
                        .padding(.bottom, 8)
                }

                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 10) {
                            Text("\(account.openCount)x dibuka")
                                .font(MuseFont.label())
                                .foregroundColor(MuseColors.ink)
                            HStack(spacing: 3) {
                                Image(systemName: "clock").font(.system(size: 13)).foregroundColor(MuseColors.textMuted)
                                Text(formatCompactDuration(account.totalSessionSeconds))
                                    .font(MuseFont.label())
                                    .foregroundColor(MuseColors.textSecondary)
                            }
                        }
                        Text(account.usageQuota == nil
                            ? "muse.ai • \(account.lastOpenedText) • Buka akun utk auto-sync"
                            : "muse.ai • \(account.lastOpenedText)")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(MuseColors.textMuted)
                            .lineLimit(1)
                    }
                    Spacer()
                    Button(action: { state.openAccount(account) }) {
                        HStack(spacing: 5) {
                            Text("Buka").font(MuseFont.labelLarge())
                            Image(systemName: "arrow.up.forward.app").font(.system(size: 15))
                        }
                        .foregroundColor(isWarmInRam ? MuseColors.ink : .white)
                        .frame(height: 36)
                        .padding(.horizontal, 14)
                        .background(isWarmInRam ? MuseColors.yellow : MuseColors.teal)
                        .clipShape(Capsule())
                        .overlay(isWarmInRam ? Capsule().stroke(MuseColors.ink, lineWidth: 1.5) : nil)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Buka \(account.label)")
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(MuseColors.canvasBg.opacity(0.65))
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .padding(.horizontal, 12)
                .padding(.bottom, 12)

                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        MuseColors.surfaceSand
                        account.accentColor.frame(width: proxy.size.width * usageRatio)
                    }
                }
                .frame(height: 4)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: 24))
        .onTapGesture { state.openAccount(account) }
    }

    private var usageRatio: CGFloat {
        guard account.openCount > 0 else { return 0 }
        return CGFloat(min(1, max(0.06, Float(account.openCount) / Float(max(1, maxOpens)))))
    }
}

struct EmptyAccountsCard: View {
    @EnvironmentObject private var state: AppState
    var isFiltered: Bool

    var body: some View {
        BentoCard(containerColor: MuseColors.surfaceWhite, shadowRadius: 0) {
            VStack(spacing: 8) {
                Text(isFiltered ? "Tidak ada profil pada filter ini" : "Belum ada akun Muse AI")
                    .font(MuseFont.title())
                    .foregroundColor(MuseColors.ink)
                    .multilineTextAlignment(.center)
                Text(isFiltered
                    ? "Coba pilih filter Semua atau tambahkan profil baru."
                    : "Tambahkan profil pertama untuk mulai login ke muse.ai dengan sesi terisolasi.")
                    .font(MuseFont.bodySmall())
                    .foregroundColor(MuseColors.textSecondary)
                    .multilineTextAlignment(.center)
                if !isFiltered {
                    Button(action: { state.showAddSheet = true }) {
                        Text("+ Tambah Profil Pertama")
                            .font(MuseFont.titleSmall())
                            .foregroundColor(MuseColors.teal)
                            .padding(.vertical, 6)
                            .padding(.horizontal, 12)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 24)
            .padding(.vertical, 28)
        }
    }
}

struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        return layout(sizes: sizes, proposal: proposal).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let positions = layout(sizes: sizes, proposal: proposal).positions
        for (index, subview) in subviews.enumerated() {
            subview.place(at: CGPoint(x: bounds.minX + positions[index].x, y: bounds.minY + positions[index].y), proposal: .unspecified)
        }
    }

    private func layout(sizes: [CGSize], proposal: ProposedViewSize) -> (size: CGSize, positions: [CGPoint]) {
        let maxWidth = proposal.width ?? .infinity
        var positions: [CGPoint] = []
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        for size in sizes {
            if x > 0 && x + size.width > maxWidth {
                x = 0
                y += rowHeight + 5
                rowHeight = 0
            }
            positions.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return (CGSize(width: maxWidth, height: y + rowHeight), positions)
    }
}
