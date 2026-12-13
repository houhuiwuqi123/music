import SwiftUI
import PhotosUI

struct CandyPlazaView: View {
    @EnvironmentObject private var plaza: CandyPlazaService
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.colorScheme) private var colorScheme
    @State private var query = ""
    @State private var selectedPlace: String?
    @State private var zoom: Double = 1
    /// 0 shows the first page in the usual order; any other value is a random draw.
    @State private var shuffleSeed = 0

    private static let pageSize = 10
    @State private var showsProfile = false
    @State private var blockCandidate: CandyPlazaListening?
    @State private var reportResult: String?

    private var visibleListeners: [CandyPlazaListening] {
        let search = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return plaza.listeners.filter { listener in
            search.isEmpty || listener.title.localizedCaseInsensitiveContains(search)
                || listener.artist.localizedCaseInsensitiveContains(search)
                || listener.ownerName.localizedCaseInsensitiveContains(search)
                || (listener.region ?? "").localizedCaseInsensitiveContains(search)
        }
        .sorted { lhs, rhs in
            if lhs.isOffline != rhs.isOffline { return !lhs.isOffline }
            return lhs.ownerName < rhs.ownerName
        }
    }

    private var markers: [CandyGlobeMarker] {
        var places: [String: CandyGlobeMarker] = [:]
        var shownRank: [String: Int] = [:]
        for listener in visibleListeners {
            guard let key = Self.placeKey(listener), let lat = listener.latitude, let lon = listener.longitude else { continue }
            var marker = places[key] ?? CandyGlobeMarker(id: key, latitude: lat, longitude: lon, online: false, count: 0)
            marker.count += 1
            marker.online = marker.online || !listener.isOffline
            marker.playing = marker.playing || (!listener.isOffline && listener.isPlaying)
            // The zoomed-in bubble shows someone playing, else someone online.
            let rank = listener.isOffline ? 0 : (listener.isPlaying ? 2 : 1)
            if rank > shownRank[key, default: -1] {
                shownRank[key] = rank
                marker.name = listener.ownerName
                marker.song = listener.artist.isEmpty ? listener.title : "\(listener.title) · \(listener.artist)"
                marker.avatar = listener.avatar
            }
            places[key] = marker
        }
        return places.values.sorted { $0.id < $1.id }.flatMap(spread)
    }

    /// Zoomed in, a place with several users (e.g. one city) fans out into one marker per user on
    /// a small ring, so each avatar, name and song can be seen. The ring keeps roughly the same size
    /// on screen at every zoom level (degrees shrink as the globe grows).
    private func spread(_ place: CandyGlobeMarker) -> [CandyGlobeMarker] {
        let people = visibleListeners.filter { Self.placeKey($0) == place.id }
        guard zoom >= Self.spreadZoom, people.count > 1, people.count <= 12 else { return [place] }
        let radius = (12.0 + 2.5 * Double(people.count)) / zoom // degrees of latitude
        let stretch = 1 / max(0.2, cos(place.latitude * .pi / 180)) // keep the ring round off the equator
        let ordered = people.sorted { lhs, rhs in
            if lhs.isOffline != rhs.isOffline { return !lhs.isOffline }
            return lhs.clientId < rhs.clientId
        }
        return ordered.enumerated().map { index, listener in
            let angle = -Double.pi / 2 + 2 * Double.pi * Double(index) / Double(ordered.count)
            var marker = CandyGlobeMarker(id: "\(place.id)#\(listener.clientId)",
                latitude: place.latitude - radius * sin(angle),
                longitude: place.longitude + radius * cos(angle) * stretch,
                online: !listener.isOffline, count: 1)
            marker.playing = !listener.isOffline && listener.isPlaying
            marker.name = listener.ownerName
            marker.song = listener.artist.isEmpty ? listener.title : "\(listener.title) · \(listener.artist)"
            marker.avatar = listener.avatar
            return marker
        }
    }

    /// Same zoom at which callouts switch to the detailed bubble.
    private static let spreadZoom: Double = 1.8

    private var listedListeners: [CandyPlazaListening] {
        guard let selectedPlace else { return visibleListeners }
        return visibleListeners.filter { Self.placeKey($0) == selectedPlace }
    }

    /// At most 10 rows. With more users, 随机 draws another 10 (online users first);
    /// the draw is stable between redraws until the button is tapped again.
    private var shownListeners: [CandyPlazaListening] {
        let all = listedListeners
        guard all.count > Self.pageSize else { return all }
        guard shuffleSeed != 0 else { return Array(all.prefix(Self.pageSize)) }
        let seed = shuffleSeed
        func draw(_ listener: CandyPlazaListening) -> Int {
            var hasher = Hasher()
            hasher.combine(seed)
            hasher.combine(listener.clientId)
            return hasher.finalize()
        }
        let picked = all.sorted { lhs, rhs in
            if lhs.isOffline != rhs.isOffline { return !lhs.isOffline }
            return draw(lhs) < draw(rhs)
        }
        return Array(picked.prefix(Self.pageSize))
    }

    var body: some View {
        if plaza.rulesAccepted { plazaBody } else { CandyRulesGate() }
    }

    private var plazaBody: some View {
        ScrollView {
            VStack(spacing: 16) {
                header
                searchBar
                globeCard
                listenerList
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 130)
        }
        .scrollIndicators(.hidden)
        .task { plaza.start() }
        .onChange(of: markers.map(\.id)) { ids in
            let places = Set(ids.map { $0.split(separator: "#").first.map(String.init) ?? $0 })
            if let selectedPlace, !places.contains(selectedPlace) { self.selectedPlace = nil }
        }
        .sheet(isPresented: $showsProfile) { CandyProfileView() }
        .alert(settings.format("mod.blockTitle", blockCandidate?.ownerName ?? ""), isPresented: Binding(
            get: { blockCandidate != nil },
            set: { if !$0 { blockCandidate = nil } }
        )) {
            Button(settings.text("mod.block"), role: .destructive) {
                if let listener = blockCandidate { plaza.block(peerID: listener.clientId, name: listener.ownerName) }
                blockCandidate = nil
            }
            Button(settings.text("cancel"), role: .cancel) { blockCandidate = nil }
        } message: {
            Text(settings.text("mod.blockMessage"))
        }
        .alert(settings.text("mod.report"), isPresented: Binding(
            get: { reportResult != nil },
            set: { if !$0 { reportResult = nil } }
        )) {
            Button(settings.text("ok"), role: .cancel) { reportResult = nil }
        } message: {
            Text(reportResult ?? "")
        }
        .alert(settings.text("plaza"), isPresented: Binding(
            get: { plaza.errorMessage != nil },
            set: { if !$0 { plaza.dismissError() } }
        )) {
            Button(settings.text("ok")) { plaza.dismissError() }
        } message: {
            Text(plaza.errorMessage ?? "")
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Spacer()
            Button { showsProfile = true } label: {
                Image(systemName: "person.crop.circle")
            }
            HStack(spacing: 6) {
                Circle()
                    .fill(plaza.connectionState == .connected ? Color.green : Color.orange)
                    .frame(width: 7, height: 7)
                Text(plaza.connectionState.title)
                    .font(.caption2.weight(.semibold))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(.ultraThinMaterial, in: Capsule())
        }
    }

    private var searchBar: some View {
        HStack(spacing: 9) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField(settings.text("pz.searchPlaceholder"), text: $query)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 42)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 15))
    }

    // MARK: Globe

    private var globeCard: some View {
        let dark = colorScheme == .dark
        let places = markers
        return ZStack {
            // Soft rim glow behind the sphere, as in the reference artwork.
            Circle()
                .fill(dark ? Color.white.opacity(0.06) : Color(red: 1, green: 0.98, blue: 0.9))
                .padding(18)
                .shadow(color: dark ? Color.white.opacity(0.12) : Color(red: 1, green: 0.93, blue: 0.7).opacity(0.9), radius: 22)
            CandyGlobeView(markers: places, selectedID: selectedPlace, dark: dark, zoom: zoom,
                           onZoom: { zoom = $0 }) { id in
                // A fanned-out user marker selects its whole place.
                withAnimation(.easeInOut(duration: 0.2)) { selectedPlace = id.map { $0.split(separator: "#").first.map(String.init) ?? $0 } }
            }
            .padding(18)
            zoomControls
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .padding(12)
            if let selectedPlace {
                placeChip(selectedPlace)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                    .padding(12)
            }
            if visibleListeners.isEmpty {
                Text(plaza.connectionState == .connected ? settings.text("pz.nobodyOnline") : plaza.connectionState.title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .padding(14)
                    .allowsHitTesting(false)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .background(dark ? Color(white: 0.08) : Color(red: 0.965, green: 0.965, blue: 0.955),
                    in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.primary.opacity(0.06), lineWidth: 1)
        }
    }

    private var zoomControls: some View {
        VStack(spacing: 0) {
            Button {
                zoom = min(CandyGlobeView.maxZoom, zoom * 1.6)
            } label: {
                Image(systemName: "plus").frame(width: 34, height: 34)
            }
            .disabled(zoom >= CandyGlobeView.maxZoom - 0.01)
            Divider().frame(width: 20)
            Button {
                let smaller: Double = zoom / 1.6
                zoom = smaller < 1.05 ? 1.0 : smaller
            } label: {
                Image(systemName: "minus").frame(width: 34, height: 34)
            }
            .disabled(zoom <= 1.001)
        }
        .font(.subheadline.weight(.semibold))
        .buttonStyle(.plain)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(settings.text("pz.zoom"))
    }

    private func placeChip(_ key: String) -> some View {
        let people = visibleListeners.filter { Self.placeKey($0) == key }
        let playing = people.contains { !$0.isOffline && $0.isPlaying }
        return HStack(spacing: 6) {
            Circle()
                .fill(playing ? Color.purple : Color.gray)
                .frame(width: 7, height: 7)
            Text(people.first?.region ?? settings.text("pz.selectedPlace")).font(.caption.weight(.semibold)).lineLimit(1)
            Text(settings.format("pz.peopleCount", people.count)).font(.caption2).foregroundStyle(.secondary)
            Button {
                withAnimation { selectedPlace = nil }
            } label: {
                Image(systemName: "xmark").font(.caption2.weight(.bold))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(settings.text("pz.clearPlace"))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(.ultraThinMaterial, in: Capsule())
    }

    // MARK: Users

    private var listenerList: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                if selectedPlace != nil {
                    Label(listedListeners.first?.region ?? settings.text("pz.selectedPlace"), systemImage: "mappin.and.ellipse").font(.headline)
                    Spacer()
                    shuffleButton
                    Button(settings.text("pz.all")) { withAnimation { selectedPlace = nil } }
                        .font(.caption.weight(.semibold))
                } else {
                    Text(settings.text("pz.onlineUsers")).font(.headline)
                    Spacer()
                    shuffleButton
                    Text("\(visibleListeners.count)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
            }
            if listedListeners.isEmpty {
                Text(query.isEmpty ? settings.text("pz.noShares") : settings.text("pz.noMatch"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 8)
            }
            ForEach(shownListeners) { listener in
                CandyListenerRow(
                    listener: listener,
                    locate: Self.placeKey(listener).map { key -> () -> Void in { withAnimation { selectedPlace = key } } },
                    report: { reason in Task { await report(listener, reason: reason) } },
                    block: { blockCandidate = listener }
                )
            }
        }
        .padding(15)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22))
    }

    @ViewBuilder
    private var shuffleButton: some View {
        if listedListeners.count > Self.pageSize {
            Button {
                withAnimation(.easeInOut(duration: 0.25)) { shuffleSeed = Int.random(in: 1...Int.max) }
            } label: {
                Label(settings.text("pz.shuffle"), systemImage: "shuffle")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Color.purple.opacity(0.14), in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityHint(settings.format("pz.shuffleHint", Self.pageSize))
        }
    }

    private func report(_ listener: CandyPlazaListening, reason: CandyReportReason) async {
        if let error = await plaza.report(listener, reason: reason) {
            reportResult = settings.format("mod.reportFailed", error)
        } else {
            reportResult = settings.text("mod.reported")
        }
    }

    /// Users whose coarse location rounds to the same 0.1° share one lit dot.
    static func placeKey(_ listener: CandyPlazaListening) -> String? {
        guard let lat = listener.latitude, let lon = listener.longitude else { return nil }
        return String(format: "%.1f,%.1f", lat, lon)
    }

}

private struct CandyListenerRow: View {
    let listener: CandyPlazaListening
    let locate: (() -> Void)?
    let report: (CandyReportReason) -> Void
    let block: () -> Void
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        HStack(spacing: 11) {
            avatar
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Text(listener.ownerName).font(.subheadline.weight(.semibold)).lineLimit(1)
                    Button { locate?() } label: {
                        Text(listener.region ?? settings.text("pz.unknownRegion")).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                    }
                    .buttonStyle(.plain)
                    .disabled(locate == nil)
                }
                Text(listener.artist.isEmpty ? listener.title : "\(listener.title) · \(listener.artist)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            if listener.isPlaying && !listener.isOffline { Image(systemName: "waveform").foregroundStyle(Color.accentColor) }
            Menu {
                Menu {
                    ForEach(CandyReportReason.allCases) { reason in
                        Button(settings.text(reason.titleKey)) { report(reason) }
                    }
                } label: {
                    Label(settings.text("mod.report"), systemImage: "exclamationmark.bubble")
                }
                Button(role: .destructive, action: block) {
                    Label(settings.text("mod.block"), systemImage: "nosign")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 24, height: 32)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(settings.text("mod.more"))
        }
        .padding(10)
        .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 14))
        .opacity(listener.isOffline ? 0.5 : 1)
    }

    @ViewBuilder private var avatar: some View {
        if let encoded = listener.avatar, let data = Data(base64Encoded: encoded), let image = UIImage(data: data) {
            Image(uiImage: image).resizable().scaledToFill()
                .frame(width: 38, height: 38)
                .clipShape(Circle())
                .overlay(alignment: .bottomTrailing) { onlineDot }
        } else {
            Circle()
                .fill(LinearGradient(colors: [.pink, .purple], startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 38, height: 38)
                .overlay(Text(String(listener.ownerName.prefix(1))).font(.subheadline.weight(.bold)).foregroundStyle(.white))
                .overlay(alignment: .bottomTrailing) { onlineDot }
        }
    }

    private var onlineDot: some View {
        Circle()
            .fill(listener.isOffline ? Color.gray : Color.green)
            .frame(width: 10, height: 10)
            .overlay(Circle().stroke(Color(uiColor: .systemBackground), lineWidth: 2))
    }
}

private struct CandyProfileView: View {
    @EnvironmentObject private var plaza: CandyPlazaService
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var photo: PhotosPickerItem?
    @State private var image: UIImage?
    @State private var removesAvatar = false
    @State private var loading = false
    @State private var profileError: String?
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        NavigationStack {
            Form {
                TextField(settings.text("pz.nickname"), text: $name)
                PhotosPicker(selection: $photo, matching: .images) {
                    Label(settings.text("pz.chooseAvatar"), systemImage: "photo")
                }
                if image != nil || (!removesAvatar && plaza.hasUnapprovedAvatar) {
                    Text(settings.text(image == nil ? "pz.notPublic" : "pz.reviewNotice"))
                        .font(.footnote).foregroundStyle(.secondary)
                }
                if let image {
                    Image(uiImage: image).resizable().scaledToFit().frame(height: 100)
                } else if !removesAvatar, let encoded = plaza.avatar,
                          let data = Data(base64Encoded: encoded), let avatar = UIImage(data: data) {
                    Image(uiImage: avatar).resizable().scaledToFit().frame(height: 100)
                }
                Button(settings.text("pz.removeAvatar"), role: .destructive) {
                    image = nil
                    photo = nil
                    loading = false
                    removesAvatar = true
                }
                if loading { ProgressView() }
                if let profileError { Text(profileError).foregroundStyle(.red) }
            }
            .disabled(loading)
            .navigationTitle(settings.text("pz.profileTitle"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(settings.text("cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(settings.text(image == nil ? "save" : "pz.submitAvatar")) {
                        loading = true
                        Task { @MainActor in
                            if await plaza.updateProfile(name: name, image: image, removeAvatar: removesAvatar) {
                                dismiss()
                            } else {
                                profileError = plaza.errorMessage
                            }
                            loading = false
                        }
                    }
                    .disabled(loading || name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || name.count > 40)
                }
            }
        }
        .onAppear { name = plaza.nickname }
        .onChange(of: photo) { item in
            guard let item else { return }
            loading = true
            Task { @MainActor in
                do {
                    guard let data = try await item.loadTransferable(type: Data.self),
                          data.count <= 10_000_000, let loaded = UIImage(data: data) else {
                        throw CocoaError(.fileReadCorruptFile)
                    }
                    guard photo == item else { return }
                    image = loaded
                    removesAvatar = false
                    profileError = nil
                } catch {
                    guard photo == item else { return }
                    profileError = settings.format("pz.avatarLoadFailed", error.localizedDescription)
                }
                loading = false
            }
        }
    }
}
