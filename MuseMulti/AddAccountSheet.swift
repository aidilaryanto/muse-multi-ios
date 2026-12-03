import SwiftUI

struct AddAccountSheet: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var label: String
    @State private var selectedAccent: AccentPreset = .TEAL

    init() {
        _label = State(initialValue: "")
    }

    private var trimmedLabel: String { label.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Tambah Akun Muse AI")
                    .font(MuseFont.headline())
                    .foregroundColor(MuseColors.ink)
                Text("Buat profil WebView baru yang terisolasi untuk login ke muse.ai.")
                    .font(MuseFont.bodySmall())
                    .foregroundColor(MuseColors.textSecondary)
            }
            TextField("Contoh: Muse 1, Studio A", text: $label)
                .font(MuseFont.body())
                .foregroundColor(MuseColors.ink)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(MuseColors.surfaceWhite)
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(MuseColors.teal, lineWidth: 1))
                .onChange(of: label) { _, newValue in
                    if newValue.count > 32 { label = String(newValue.prefix(32)) }
                }
            VStack(alignment: .leading, spacing: 10) {
                Text("Warna Aksen Profil").font(MuseFont.labelLarge()).foregroundColor(MuseColors.ink)
                HStack(spacing: 12) {
                    ForEach(AccentPreset.allCases, id: \.self) { preset in
                        let isSelected = preset == selectedAccent
                        Button(action: { selectedAccent = preset }) {
                            ZStack {
                                Circle()
                                    .fill(preset.color.opacity(isSelected ? 0.28 : 0.16))
                                    .frame(width: 44, height: 44)
                                Circle()
                                    .stroke(isSelected ? MuseColors.ink : MuseColors.borderSubtle, lineWidth: isSelected ? 2.5 : 1)
                                    .frame(width: 44, height: 44)
                                if isSelected {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 18, weight: .bold))
                                        .foregroundColor(MuseColors.ink)
                                } else {
                                    Circle().fill(preset.color).frame(width: 16, height: 16)
                                }
                            }
                            .frame(width: 44, height: 44)
                            .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(preset.label)
                    }
                }
            }
            HStack(spacing: 10) {
                Image(systemName: "lock.fill").font(.system(size: 18)).foregroundColor(MuseColors.tealInk)
                Text("Cookie, cache, dan sesi login dipisahkan sepenuhnya dari akun lain.")
                    .font(MuseFont.bodySmall())
                    .foregroundColor(MuseColors.tealInk)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(MuseColors.tealBg)
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(MuseColors.tealSoft, lineWidth: 1))
            Button(action: {
                state.createAndOpenAccount(label: trimmedLabel, accentId: selectedAccent.id)
                dismiss()
            }) {
                Text("Buat & Buka Muse AI")
                    .font(MuseFont.labelLarge())
                    .foregroundColor(trimmedLabel.isEmpty ? MuseColors.textMuted : MuseColors.ink)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(trimmedLabel.isEmpty ? MuseColors.surfaceSand : MuseColors.yellow)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(MuseColors.ink, lineWidth: 2))
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(trimmedLabel.isEmpty)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 24)
        .background(MuseColors.canvasBg)
        .onAppear {
            if label.isEmpty { label = state.repository.nextSuggestedLabel(accounts: state.accounts) }
        }
    }
}
