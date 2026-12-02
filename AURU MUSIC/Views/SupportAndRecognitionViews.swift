import AVFoundation
import CryptoKit
import ShazamKit
import SwiftUI

/// Music recognition: Apple's ShazamKit first (streaming match against the Shazam catalog),
/// ACRCloud as a fallback with the same recording when Shazam finds nothing within the window.
/// ShazamKit must be enabled for the App ID (developer.apple.com → Identifiers → App Services).
@MainActor
final class SongRecognitionService: NSObject, ObservableObject {
    enum State: Equatable { case idle, listening, found, failed(String), denied, unavailable }

    @Published private(set) var state: State = .idle
    @Published private(set) var title = ""
    @Published private(set) var artist = ""
    @Published private(set) var artworkURL: URL?
    @Published private(set) var appleMusicURL: URL?

    /// How long to listen before giving up on Shazam and asking ACRCloud.
    private static let listenSeconds: UInt64 = 12

    private enum ACRCloud {
        static let host = "identify-ap-southeast-1.acrcloud.com"
        static let accessKey = "4b4e7a046007a357be1743088cb74a6e"
        static let accessSecret = "MisLNrNBsjsDMiIW0lWwnmGfYOZxpgNAlbTab9IL"
        static let path = "/v1/identify"
    }

    private let engine = AVAudioEngine()
    private var shazam: SHSession?
    private var sampleFile: AVAudioFile?
    private var recordingURL: URL?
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
        removeRecording()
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

            // The same buffers go to ShazamKit and into an AAC file kept for the ACRCloud fallback.
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("auru-recognition-\(UUID().uuidString).m4a")
            let file = try AVAudioFile(forWriting: url, settings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: format.sampleRate,
                AVNumberOfChannelsKey: format.channelCount,
                AVEncoderBitRateKey: 96_000,
            ], commonFormat: format.commonFormat, interleaved: format.isInterleaved)
            let session = SHSession()
            session.delegate = self
            input.installTap(onBus: 0, bufferSize: 4096, format: format) { buffer, time in
                session.matchStreamingBuffer(buffer, at: time)
                try? file.write(from: buffer)
            }
            engine.prepare()
            try engine.start()
            shazam = session
            sampleFile = file
            recordingURL = url
            state = .listening

            recognitionTask = Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: Self.listenSeconds * 1_000_000_000)
                guard !Task.isCancelled, let self, self.generation == attempt, self.state == .listening else { return }
                await self.fallBackToACRCloud(attempt: attempt)
            }
        } catch {
            stopCapture()
            removeRecording()
            state = .failed(error.localizedDescription)
            restoreAudioSession()
        }
    }

    // MARK: Results

    fileprivate func shazamFound(_ item: SHMatchedMediaItem?, attempt: Int) {
        guard generation == attempt, state == .listening, let item, let title = item.title, !title.isEmpty else { return }
        finish(title: title, artist: item.artist ?? "", artworkURL: item.artworkURL, appleMusicURL: item.appleMusicURL)
    }

    private func fallBackToACRCloud(attempt: Int) async {
        guard let url = recordingURL else { return }
        stopCapture() // also closes the file so the AAC data is complete
        do {
            let result = try await identifyRecording(at: url)
            guard generation == attempt else { return }
            finish(title: result.title, artist: result.artist, artworkURL: result.artworkURL, appleMusicURL: nil)
        } catch {
            guard generation == attempt else { return }
            state = .failed(error.localizedDescription)
            removeRecording()
            restoreAudioSession()
        }
    }

    private func finish(title: String, artist: String, artworkURL: URL?, appleMusicURL: URL?) {
        generation += 1
        recognitionTask?.cancel()
        recognitionTask = nil
        stopCapture()
        removeRecording()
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
        sampleFile = nil
    }

    private func restoreAudioSession() {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.allowAirPlay])
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    private func removeRecording() {
        if let recordingURL { try? FileManager.default.removeItem(at: recordingURL) }
        recordingURL = nil
    }

    // MARK: ACRCloud fallback

    private func identifyRecording(at url: URL) async throws -> RecognitionResult {
        let sample = try Data(contentsOf: url)
        guard !sample.isEmpty else { throw RecognitionError.recordingFailed }

        let timestamp = String(Int(Date().timeIntervalSince1970))
        let stringToSign = ["POST", ACRCloud.path, ACRCloud.accessKey, "audio", "1", timestamp].joined(separator: "\n")
        let key = SymmetricKey(data: Data(ACRCloud.accessSecret.utf8))
        let authentication = HMAC<Insecure.SHA1>.authenticationCode(for: Data(stringToSign.utf8), using: key)
        let signature = Data(authentication).base64EncodedString()
        let boundary = "Boundary-\(UUID().uuidString)"

        guard let endpoint = URL(string: "https://\(ACRCloud.host)\(ACRCloud.path)") else {
            throw RecognitionError.invalidResponse
        }
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 25
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.httpBody = multipartBody(boundary: boundary, fields: [
            "access_key": ACRCloud.accessKey,
            "data_type": "audio",
            "signature_version": "1",
            "signature": signature,
            "sample_bytes": String(sample.count),
            "timestamp": timestamp
        ], sample: sample)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw RecognitionError.serverUnavailable
        }
        return try parseResponse(data)
    }

    private func multipartBody(boundary: String, fields: [String: String], sample: Data) -> Data {
        var body = Data()
        for (name, value) in fields {
            body.append("--\(boundary)\r\nContent-Disposition: form-data; name=\"\(name)\"\r\n\r\n\(value)\r\n".data(using: .utf8)!)
        }
        body.append("--\(boundary)\r\nContent-Disposition: form-data; name=\"sample\"; filename=\"sample.m4a\"\r\nContent-Type: audio/mp4\r\n\r\n".data(using: .utf8)!)
        body.append(sample)
        body.append("\r\n--\(boundary)--\r\n".data(using: .utf8)!)
        return body
    }

    private func parseResponse(_ data: Data) throws -> RecognitionResult {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let status = root["status"] as? [String: Any],
              let code = status["code"] as? Int else { throw RecognitionError.invalidResponse }
        guard code == 0,
              let metadata = root["metadata"] as? [String: Any],
              let songs = metadata["music"] as? [[String: Any]],
              let song = songs.first,
              let title = song["title"] as? String else {
            if code == 1001 { throw RecognitionError.noMatch }
            let message = status["msg"] as? String
            throw RecognitionError.service(message ?? "ACRCloud error \(code)")
        }
        let artists = (song["artists"] as? [[String: Any]])?.compactMap { $0["name"] as? String } ?? []
        let external = song["external_metadata"] as? [String: Any]
        let spotify = external?["spotify"] as? [String: Any]
        let album = spotify?["album"] as? [String: Any]
        let images = album?["images"] as? [[String: Any]]
        let artworkURL = (images?.first?["url"] as? String).flatMap(URL.init(string:))
        return RecognitionResult(title: title, artist: artists.joined(separator: ", "), artworkURL: artworkURL)
    }

    private struct RecognitionResult {
        let title: String
        let artist: String
        let artworkURL: URL?
    }

    private enum RecognitionError: LocalizedError {
        case recordingFailed, invalidResponse, serverUnavailable, noMatch, service(String)

        var errorDescription: String? {
            switch self {
            case .recordingFailed: return L10n.text("recognitionFailed")
            case .invalidResponse, .serverUnavailable: return L10n.text("recognitionServiceDown")
            case .noMatch: return ""
            case .service(let message): return message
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
        // No match yet (or a ShazamKit error such as the App Service not being enabled): keep
        // recording; when the listening window ends the same audio goes to ACRCloud.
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
                AsyncImage(url: recognizer.artworkURL) { image in image.resizable().scaledToFill() } placeholder: {
                    Image(systemName: "music.note").font(.largeTitle)
                }
                .frame(width: 84, height: 84)
                .clipShape(RoundedRectangle(cornerRadius: 18))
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
