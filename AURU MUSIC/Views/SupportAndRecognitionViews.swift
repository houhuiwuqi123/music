import AVFoundation
import ShazamKit
import SwiftUI

/// Stream microphone buffers directly to ShazamKit without saving a recording.
/// ShazamKit must be enabled for the App ID (developer.apple.com → Identifiers → App Services).
@MainActor
final class SongRecognitionService: NSObject, ObservableObject {
    enum State: Equatable { case idle, listening, found, failed(String), denied, unavailable }

    @Published private(set) var state: State = .idle
    @Published private(set) var title = ""
    @Published private(set) var artist = ""
    @Published private(set) var artworkURL: URL?
    @Published private(set) var appleMusicURL: URL?

    private static let listenSeconds: UInt64 = 12

    private let engine = AVAudioEngine()
    private var shazam: SHSession?
    private var recognitionTask: Task<Void, Never>?
    /// Bumped on every start/stop so late ShazamKit callbacks from an old attempt are ignored.
    private var generation = 0

    func toggle() {
        state == .listening ? stop() : requestPermissionAndStart()
    }

    func stop() {
        generation += 1
        recognitionTask?.cancel()
        recognitionTask = nil
        stopCapture()
        restoreAudioSession()
        if state == .listening { state = .idle }
    }

    private func requestPermissionAndStart() {
        AVAudioSession.sharedInstance().requestRecordPermission { [weak self] granted in
            Task { @MainActor in
                guard let self else { return }
                if granted { self.start() } else { self.state = .denied }
            }
        }
    }

    private func start() {
        stop()
        title = ""
        artist = ""
        artworkURL = nil
        appleMusicURL = nil
        let attempt = generation

        do {
            let audioSession = AVAudioSession.sharedInstance()
            try audioSession.setCategory(.record, mode: .measurement, options: [.allowBluetooth])
            try audioSession.setActive(true)

            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            guard format.sampleRate > 0, format.channelCount > 0 else { throw RecognitionError.recordingFailed }

            let session = SHSession()
            session.delegate = self
            input.installTap(onBus: 0, bufferSize: 4096, format: format) { buffer, time in
                session.matchStreamingBuffer(buffer, at: time)
            }
            engine.prepare()
            try engine.start()
            shazam = session
            state = .listening

            recognitionTask = Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: Self.listenSeconds * 1_000_000_000)
                guard !Task.isCancelled, let self, self.generation == attempt, self.state == .listening else { return }
                self.stop()
                self.state = .failed("")
            }
        } catch {
            stopCapture()
            state = .failed(error.localizedDescription)
            restoreAudioSession()
        }
    }

    // MARK: Results

    fileprivate func shazamFound(_ item: SHMatchedMediaItem?, attempt: Int) {
        guard generation == attempt, state == .listening, let item, let title = item.title, !title.isEmpty else { return }
        let link = item.appleMusicURL.flatMap { url -> URL? in
            guard url.scheme?.lowercased() == "https", url.host?.lowercased() == "music.apple.com",
                  url.user == nil, url.password == nil, url.path.count > 1 else { return nil }
            return url
        }
        let artwork = link != nil && item.artworkURL?.scheme?.lowercased() == "https" ? item.artworkURL : nil
        finish(title: title, artist: item.artist ?? "", artworkURL: artwork, appleMusicURL: link)
    }

    private func finish(title: String, artist: String, artworkURL: URL?, appleMusicURL: URL?) {
        generation += 1
        recognitionTask?.cancel()
        recognitionTask = nil
        stopCapture()
        self.title = title
        self.artist = artist
        self.artworkURL = artworkURL
        self.appleMusicURL = appleMusicURL
        state = .found
        restoreAudioSession()
    }

    // MARK: Audio

    private func stopCapture() {
        if engine.isRunning { engine.stop() }
        engine.inputNode.removeTap(onBus: 0)
        shazam?.delegate = nil
        shazam = nil
    }

    private func restoreAudioSession() {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.allowAirPlay])
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    private enum RecognitionError: LocalizedError {
        case recordingFailed

        var errorDescription: String? {
            switch self {
            case .recordingFailed: return L10n.text("recognitionFailed")
            }
        }
    }
}

extension SongRecognitionService: SHSessionDelegate {
    nonisolated func session(_ session: SHSession, didFind match: SHMatch) {
        let item = match.mediaItems.first
        Task { @MainActor in
            guard self.shazam === session else { return }
            self.shazamFound(item, attempt: self.generation)
        }
    }

    nonisolated func session(_ session: SHSession, didNotFindMatchFor signature: SHSignature, error: Error?) {
        guard error != nil else { return }
        Task { @MainActor in
            guard self.shazam === session else { return }
            self.stop()
            self.state = .failed(L10n.text("recognitionServiceDown"))
        }
    }
}

struct SongRecognitionView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var player: MusicPlayerViewModel
    @Environment(\.dismiss) private var dismiss
    @StateObject private var recognizer = SongRecognitionService()
    @State private var pulse = false

    var body: some View {
        NavigationStack {
            ZStack {
                DarkBackground()
                VStack(spacing: 34) {
                    Spacer()
                    radar
                    result
                    Button {
                        if recognizer.state != .listening { player.pause() }
                        recognizer.toggle()
                    } label: {
                        Label(
                            settings.text(recognizer.state == .listening ? "stopRecognizing" : "startRecognizing"),
                            systemImage: recognizer.state == .listening ? "stop.fill" : "waveform"
                        )
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.purple)
                    .padding(.horizontal, 38)
                    Spacer()
                }
            }
            .navigationTitle(settings.text("recognizeMusic"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: { Image(systemName: "chevron.down") }
                }
            }
        }
        .preferredColorScheme(.dark)
        .onAppear { pulse = true }
        .onChange(of: recognizer.state) { state in
            guard state == .listening else { return }
            pulse = false
            DispatchQueue.main.async { pulse = true }
        }
        .onDisappear { recognizer.stop() }
    }

    private var radar: some View {
        ZStack {
            ForEach(0..<3, id: \.self) { index in
                Circle()
                    .stroke(Color.purple.opacity(0.45 - Double(index) * 0.1), lineWidth: 2)
                    .frame(width: 130, height: 130)
                    .scaleEffect(recognizer.state == .listening && pulse ? 2.15 : 0.75)
                    .opacity(recognizer.state == .listening && pulse ? 0 : 0.7)
                    .animation(
                        recognizer.state == .listening
                            ? .easeOut(duration: 2).repeatForever(autoreverses: false).delay(Double(index) * 0.55)
                            : .default,
                        value: pulse
                    )
            }
            Circle()
                .fill(.ultraThinMaterial)
                .frame(width: 126, height: 126)
                .overlay {
                    Image(systemName: "shazam.logo")
                        .font(.system(size: 52, weight: .bold))
                        .foregroundStyle(.purple)
                }
                .shadow(color: .purple.opacity(0.45), radius: 30)
        }
        .frame(height: 280)
    }

    @ViewBuilder private var result: some View {
        switch recognizer.state {
        case .found:
            VStack(spacing: 10) {
                if let artwork = recognizer.artworkURL, let destination = recognizer.appleMusicURL {
                    Link(destination: destination) {
                        AsyncImage(url: artwork) { phase in
                            if let image = phase.image { image.resizable().scaledToFit() }
                            else { Image(systemName: "music.note").font(.largeTitle) }
                        }
                        .frame(width: 84, height: 84)
                    }
                    .accessibilityLabel(settings.text("openAppleMusic"))
                } else {
                    Image(systemName: "music.note").font(.largeTitle).accessibilityHidden(true)
                }
                Text(recognizer.title).font(.title2.bold()).multilineTextAlignment(.center)
                Text(recognizer.artist).foregroundStyle(.secondary)
                if let url = recognizer.appleMusicURL {
                    Link(destination: url) {
                        Label(settings.text("openAppleMusic"), systemImage: "arrow.up.forward.app")
                            .font(.subheadline.weight(.semibold))
                    }
                    .tint(.purple)
                    .padding(.top, 4)
                }
            }
        case .listening:
            Text(settings.text("recognizing")).font(.title3.bold())
        case .failed(let detail):
            VStack(spacing: 6) {
                Text(settings.text("noRecognition"))
                if !detail.isEmpty { Text(detail).font(.caption) }
            }
            .foregroundStyle(.secondary).multilineTextAlignment(.center)
        case .denied:
            Text(settings.text("microphoneDenied")).foregroundStyle(.orange).multilineTextAlignment(.center)
        case .unavailable:
            Text(settings.text("recognitionDevelopmentDisabled"))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        case .idle:
            Text(settings.text("recognizeHint")).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
    }
}
