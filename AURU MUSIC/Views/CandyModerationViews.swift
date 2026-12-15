import SwiftUI

/// Shown in place of the Plaza until the community rules are accepted. Nothing connects or is
/// published before that.
struct CandyRulesGate: View {
    @EnvironmentObject private var settings: AppSettings
    @State private var showsRules = false

    var body: some View {
        VStack(spacing: 18) {
            Spacer()
            Image(systemName: "sparkles")
                .font(.system(size: 52, weight: .semibold))
                .foregroundStyle(.purple)
                .frame(width: 112, height: 112)
                .background(.ultraThinMaterial, in: Circle())
                .shadow(color: .purple.opacity(0.4), radius: 26)
            Text(settings.text("rules.title")).font(.title2.bold())
            Text(settings.text("rules.gate"))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 34)
            Button { showsRules = true } label: {
                Text(settings.text("rules.open"))
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.borderedProminent)
            .tint(.purple)
            .padding(.horizontal, 38)
            Spacer()
            Spacer()
        }
        .sheet(isPresented: $showsRules) { CandyRulesSheet() }
    }
}

/// Both choices accept the rules. Only the explicit sharing action publishes listening activity.
struct CandyRulesSheet: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var plaza: CandyPlazaService
    @Environment(\.dismiss) private var dismiss
    private func enter(sharing: Bool) {
        plaza.acceptRules(sharesListening: sharing)
        dismiss()
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text(settings.text("rules.body"))
                        .font(.body)
                        .fixedSize(horizontal: false, vertical: true)
                    VStack(spacing: 12) {
                        Text(settings.text("rules.shareNotice"))
                            .font(.subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                        Button { enter(sharing: true) } label: {
                            Text(settings.text("rules.agreeShare"))
                                .font(.headline)
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.purple)
                        Button { enter(sharing: false) } label: {
                            Text(settings.text("rules.agreeBrowse"))
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .buttonStyle(.bordered)
                    }
                    .padding(16)
                    .glassCard(cornerRadius: 18)
                }
                .padding(20)
            }
            .background(DarkBackground())
            .navigationTitle(settings.text("rules.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(settings.text("cancel")) { dismiss() }
                }
            }
        }
    }
}

/// Settings → Blocked People.
struct CandyBlockedListView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var plaza: CandyPlazaService

    var body: some View {
        List {
            if plaza.blockedPeers.isEmpty {
                Text(settings.text("mod.noBlocked")).foregroundStyle(.secondary)
            }
            ForEach(plaza.blockedPeers) { peer in
                HStack(spacing: 12) {
                    Circle()
                        .fill(LinearGradient(colors: [.pink, .purple], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 34, height: 34)
                        .overlay(Text(String(peer.name.prefix(1))).font(.subheadline.weight(.bold)).foregroundStyle(.white))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(peer.name).font(.body.weight(.semibold)).lineLimit(1)
                        Text(peer.date.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(settings.language.locale)))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button(settings.text("mod.unblock")) { plaza.unblock(peerID: peer.id) }
                        .buttonStyle(.bordered)
                        .tint(.purple)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(DarkBackground())
        .navigationTitle(settings.text("mod.blockedUsers"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Settings → Community Rules (read-only, after they were accepted).
struct CandyRulesDocumentView: View {
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        ScrollView {
            Text(settings.text("rules.body"))
                .font(.body)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(20)
        }
        .background(DarkBackground())
        .navigationTitle(settings.text("rules.title"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
