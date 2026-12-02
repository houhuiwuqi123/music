import AVFoundation
import Combine
import Foundation
import UniformTypeIdentifiers
import UIKit

@MainActor
final class LocalMusicLibrary: ObservableObject {
    @Published private(set) var tracks: [Track] = []
    @Published private(set) var videos: [LocalVideo] = []
    @Published private(set) var isImporting = false
    @Published var importError: String?

    // `.item` also allows LRC sidecars and provider-specific media types.
    static let importableTypes: [UTType] = [.item]

    static let supportedAudioExtensions: Set<String> = [
        "aac", "ac3", "aif", "aifc", "aiff", "amr", "au", "caf", "eac3", "flac",
        "m4a", "m4b", "m4p", "mp1", "mp2", "mp3", "mpa", "ogg", "oga", "opus",
        "snd", "wav", "wave", "wma"
    ]
    static let supportedVideoExtensions: Set<String> = [
        "3g2", "3gp", "avi", "m2ts", "m4v", "mkv", "mov", "mp4", "mpeg", "mpg", "mts", "ts", "webm"
    ]

    private let fileManager = FileManager.default
    private let indexFileName = "music-library.json"
    private let videoIndexFileName = "video-library.json"
    private let hiddenTracksFileName = "hidden-tracks.json"
    private let audioFolderName = "Imported Music"
    private var hiddenTrackPaths: Set<String> = []

    init() {
        loadHiddenTrackPaths()
        loadLibrary()
        deduplicateTracks()
    }

    /// Songs received from the plaza (Documents/Candy Downloads) stay out of the library until the
    /// user taps 导入 in the receive list, which copies them in.
    static let plazaDownloadsFolder = "Candy Downloads"

    static func isPlazaDownload(_ url: URL) -> Bool {
        url.standardizedFileURL.pathComponents.contains(plazaDownloadsFolder)
    }

    func refreshDocuments() async {
        importError = nil
        do {
            let documents = try documentsURL()
            _ = try audioFolderURL()
            let discovered = fileManager.enumerator(
                at: documents,
                includingPropertiesForKeys: [.isRegularFileKey],
                options: [.skipsHiddenFiles, .skipsPackageDescendants]
            )?
            .compactMap { $0 as? URL }
            .filter {
                (Self.isSupported($0) || Self.isLyrics($0))
                    && !hiddenTrackPaths.contains($0.standardizedFileURL.path)
                    && !Self.isPlazaDownload($0)
            } ?? []

            let uniqueURLs = Dictionary(grouping: discovered, by: { $0.standardizedFileURL.path })
                .compactMap { $0.value.first }
            let knownPaths = Set((tracks.map(\.fileURL) + videos.map(\.fileURL)).map { $0.standardizedFileURL.path })
            let newURLs = uniqueURLs.filter {
                Self.isSupported($0) && !knownPaths.contains($0.standardizedFileURL.path)
            }
            var failures: [String] = []

            for url in newURLs {
                do {
                    if Self.isVideo(url) {
                        videos.append(try await makeVideo(from: url))
                    } else {
                        let track = try await makeTrack(from: url)
                        if !containsDuplicate(of: track, in: tracks) { tracks.append(track) }
                    }
                } catch {
                    failures.append("\(url.lastPathComponent): \(error.localizedDescription)")
                }
            }
            tracks.removeAll { !fileManager.fileExists(atPath: $0.fileURL.path) || Self.isPlazaDownload($0.fileURL) }
            videos.removeAll { !fileManager.fileExists(atPath: $0.fileURL.path) || Self.isPlazaDownload($0.fileURL) }
            for url in uniqueURLs.filter({ Self.isLyrics($0) }) {
                do {
                    guard let track = try matchingLyricsTrack(for: url),
                          track.lyricsWereEdited != true,
                          track.lyrics?.isEmpty != false else { continue }
                    let lyrics = try readLyrics(from: url)
                    if let index = tracks.firstIndex(where: { $0.id == track.id }) {
                        tracks[index].lyrics = lyrics
                    }
                } catch {
                    failures.append("\(url.lastPathComponent): \(error.localizedDescription)")
                }
            }
            tracks.sort { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
            videos.sort { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
            saveLibrary()
            reportFailures(failures, action: "read")
        } catch {
            importError = error.localizedDescription
        }
    }

    func importFiles(from urls: [URL]) async {
        guard !isImporting else { return }
        isImporting = true
        defer { isImporting = false }
        importError = nil

        do {
            let folder = try audioFolderURL()
            var imported: [Track] = []
            var importedVideos: [LocalVideo] = []
            var failures: [String] = []
            var sourceTrackIDs: [URL: UUID] = [:]

            for sourceURL in urls where !Self.isLyrics(sourceURL) {
                guard Self.isSupported(sourceURL) else {
                    failures.append(sourceURL.lastPathComponent)
                    continue
                }
                do {
                    let result = try await importFile(sourceURL, into: folder)
                    switch result {
                    case .audio(let track):
                        if let existing = (tracks + imported).first(where: {
                            duplicateSignature(for: $0) == duplicateSignature(for: track)
                        }) {
                            sourceTrackIDs[sourceURL] = existing.id
                            try? fileManager.removeItem(at: track.fileURL)
                        } else {
                            sourceTrackIDs[sourceURL] = track.id
                            imported.append(track)
                        }
                    case .video(let video): importedVideos.append(video)
                    }
                } catch {
                    failures.append("\(sourceURL.lastPathComponent): \(error.localizedDescription)")
                }
            }

            tracks.append(contentsOf: imported)
            videos.append(contentsOf: importedVideos)
            for sourceURL in urls where Self.isLyrics(sourceURL) {
                do {
                    guard let track = try matchingLyricsTrack(for: sourceURL, sourceTrackIDs: sourceTrackIDs) else {
                        throw LyricsImportError.noMatchingTrack
                    }
                    let lyrics = try readLyrics(from: sourceURL)
                    let destination = track.fileURL.deletingPathExtension().appendingPathExtension("lrc")
                    try Data(lyrics.utf8).write(to: destination, options: .atomic)
                    updateLyrics(lyrics, for: track.id)
                } catch {
                    failures.append("\(sourceURL.lastPathComponent): \(error.localizedDescription)")
                }
            }
            tracks.sort { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
            videos.sort { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
            saveLibrary()
            reportFailures(failures, action: "import")
        } catch {
            importError = error.localizedDescription
        }
    }

    private enum ImportedMedia {
        case audio(Track)
        case video(LocalVideo)
    }

    private func importFile(_ sourceURL: URL, into folder: URL) async throws -> ImportedMedia {
        let hasAccess = sourceURL.startAccessingSecurityScopedResource()
        defer { if hasAccess { sourceURL.stopAccessingSecurityScopedResource() } }

        let destination = uniqueDestination(for: sourceURL, in: folder)
        do {
            try coordinatedCopy(from: sourceURL, to: destination)
            if Self.isVideo(destination) {
                return .video(try await makeVideo(from: destination))
            }
            return .audio(try await makeTrack(from: destination))
        } catch {
            try? fileManager.removeItem(at: destination)
            throw error
        }
    }

    private func coordinatedCopy(from source: URL, to destination: URL) throws {
        let coordinator = NSFileCoordinator()
        var coordinationError: NSError?
        var copyError: Error?

        coordinator.coordinate(readingItemAt: source, options: [], error: &coordinationError) { readableURL in
            do {
                try fileManager.copyItem(at: readableURL, to: destination)
            } catch {
                copyError = error
            }
        }

        if let coordinationError { throw coordinationError }
        if let copyError { throw copyError }
    }

    func removeTracks(at offsets: IndexSet) {
        for index in offsets {
            try? fileManager.removeItem(at: tracks[index].fileURL)
        }
        for index in offsets.sorted(by: >) {
            tracks.remove(at: index)
        }
        saveLibrary()
    }

    @discardableResult
    func removeTrack(id: UUID, deleteFile: Bool = true) -> Bool {
        guard let index = tracks.firstIndex(where: { $0.id == id }) else { return true }
        let path = tracks[index].fileURL.standardizedFileURL.path
        if deleteFile {
            do {
                try fileManager.removeItem(at: tracks[index].fileURL)
            } catch let error as CocoaError where error.code == .fileNoSuchFile {
                // A file already removed outside the app only needs index cleanup.
            } catch {
                importError = "\(tracks[index].fileURL.lastPathComponent): \(error.localizedDescription)"
                return false
            }
            hiddenTrackPaths.remove(path)
        } else {
            hiddenTrackPaths.insert(path)
        }
        tracks.remove(at: index)
        saveHiddenTrackPaths()
        saveLibrary()
        return true
    }

    func updateArtwork(_ artworkData: Data, for trackID: UUID) {
        guard let index = tracks.firstIndex(where: { $0.id == trackID }) else { return }
        tracks[index].artworkData = artworkData
        tracks[index].artworkWasEdited = true
        saveLibrary()
    }

    func importArtwork(from url: URL, for trackID: UUID) throws {
        try updateArtwork(from: readSecurityScopedData(from: url), for: trackID)
    }

    func updateArtwork(from sourceData: Data, for trackID: UUID) throws {
        updateArtwork(try normalizedArtworkData(from: sourceData), for: trackID)
    }

    func normalizedArtworkData(from sourceData: Data) throws -> Data {
        guard let image = UIImage(data: sourceData) else { throw CocoaError(.fileReadCorruptFile) }

        let maxDimension: CGFloat = 1600
        let scale = min(1, maxDimension / max(image.size.width, image.size.height))
        let targetSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: targetSize)
        let normalizedImage = renderer.image { _ in image.draw(in: CGRect(origin: .zero, size: targetSize)) }
        guard let normalizedData = normalizedImage.jpegData(compressionQuality: 0.9) else {
            throw CocoaError(.fileWriteUnknown)
        }
        return normalizedData
    }

    func renameTrack(id: UUID, to name: String) {
        let cleaned = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty, let index = tracks.firstIndex(where: { $0.id == id }) else { return }
        tracks[index].title = cleaned
        tracks[index].titleWasEdited = true
        tracks.sort { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        saveLibrary()
    }

    func updateTrackInfo(id: UUID, title: String, artist: String) {
        let cleanedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanedArtist = artist.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedTitle.isEmpty, !cleanedArtist.isEmpty,
              let index = tracks.firstIndex(where: { $0.id == id }) else { return }
        tracks[index].title = cleanedTitle
        tracks[index].artist = cleanedArtist
        tracks[index].titleWasEdited = true
        tracks[index].artistWasEdited = true
        tracks.sort { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        saveLibrary()
    }

    func updateVideoInfo(id: UUID, title: String, artist: String) {
        let cleanedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanedArtist = artist.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedTitle.isEmpty, !cleanedArtist.isEmpty,
              let index = videos.firstIndex(where: { $0.id == id }) else { return }
        videos[index].title = cleanedTitle
        videos[index].artist = cleanedArtist
        videos[index].titleWasEdited = true
        videos[index].artistWasEdited = true
        videos.sort { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        saveLibrary()
    }

    func removeVideo(id: UUID, deleteFile: Bool = true) {
        guard let index = videos.firstIndex(where: { $0.id == id }) else { return }
        if deleteFile { try? fileManager.removeItem(at: videos[index].fileURL) }
        videos.remove(at: index)
        saveLibrary()
    }

    func updateLyrics(_ lyrics: String, for trackID: UUID) {
        guard let index = tracks.firstIndex(where: { $0.id == trackID }) else { return }
        tracks[index].lyrics = lyrics
        tracks[index].lyricsWereEdited = true
        saveLibrary()
    }

    func readSecurityScopedData(from url: URL) throws -> Data {
        let hasAccess = url.startAccessingSecurityScopedResource()
        defer { if hasAccess { url.stopAccessingSecurityScopedResource() } }

        let coordinator = NSFileCoordinator()
        var coordinationError: NSError?
        var readResult: Result<Data, Error>?
        coordinator.coordinate(readingItemAt: url, options: [], error: &coordinationError) { readableURL in
            readResult = Result { try Data(contentsOf: readableURL) }
        }
        if let coordinationError { throw coordinationError }
        guard let readResult else { throw CocoaError(.fileReadUnknown) }
        return try readResult.get()
    }

    private enum LyricsImportError: LocalizedError {
        case noMatchingTrack
        case ambiguousMatch

        var errorDescription: String? {
            switch self {
            case .noMatchingTrack: return "No song with the same filename. Import the matching song first or select it together with the lyrics."
            case .ambiguousMatch: return "Multiple songs have the same filename. Select the matching song together with the lyrics."
            }
        }
    }

    private func readLyrics(from url: URL) throws -> String {
        let data = try readSecurityScopedData(from: url)
        guard let lyrics = String(data: data, encoding: .utf8) else {
            throw CocoaError(.fileReadInapplicableStringEncoding)
        }
        return lyrics
    }

    private func matchingLyricsTrack(for url: URL, sourceTrackIDs: [URL: UUID] = [:]) throws -> Track? {
        let stem = Self.lyricsStem(for: url)
        let directory = url.deletingLastPathComponent().standardizedFileURL
        let selectedSources = sourceTrackIDs.filter { Self.lyricsStem(for: $0.key) == stem }
        let nearbySources = selectedSources.filter {
            $0.key.deletingLastPathComponent().standardizedFileURL == directory
        }
        let selectedIDs = Set((nearbySources.isEmpty ? selectedSources : nearbySources).values)
        if selectedIDs.count > 1 { throw LyricsImportError.ambiguousMatch }
        if let id = selectedIDs.first { return tracks.first { $0.id == id } }

        let candidates = tracks.filter { Self.lyricsStem(for: $0.fileURL) == stem }
        let nearby = candidates.filter {
            $0.fileURL.deletingLastPathComponent().standardizedFileURL == directory
        }
        let matches = nearby.isEmpty ? candidates : nearby
        if matches.count > 1 { throw LyricsImportError.ambiguousMatch }
        return matches.first
    }

    private static func lyricsStem(for url: URL) -> String {
        url.deletingPathExtension().lastPathComponent
            .precomposedStringWithCanonicalMapping
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
    }

    private func reportFailures(_ failures: [String], action: String) {
        guard !failures.isEmpty else { return }
        let summary = failures.prefix(5).joined(separator: "\n")
        let remaining = failures.count > 5 ? "\n… \(failures.count - 5) more failed files." : ""
        importError = "Unable to \(action) \(failures.count) file(s):\n\(summary)\(remaining)"
    }

    private func makeTrack(from url: URL) async throws -> Track {
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration).seconds
        let metadata = try await asset.load(.commonMetadata)
        let inferred = inferMediaInfo(from: url)
        let filenameStem = cleanFilenameStem(url)

        let metadataTitle = await metadata.text(for: .commonIdentifierTitle)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let metadataArtist = await metadata.text(for: .commonIdentifierArtist)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = metadataTitle.flatMap { $0.isEmpty || $0 == filenameStem ? nil : $0 } ?? inferred.title
        let artist = metadataArtist.flatMap { isUnknownArtist($0) ? nil : $0 } ?? inferred.artist ?? "Unknown Artist"
        let album = await metadata.text(for: .commonIdentifierAlbumName) ?? "Unknown Album"
        let artworkData = await metadata.data(for: .commonIdentifierArtwork)
        let embeddedLyrics = await metadata.text(containingIdentifier: "lyrics")

        return Track(
            title: title,
            artist: artist,
            albumName: album,
            duration: duration.isFinite ? duration : 0,
            fileURL: url,
            artworkData: artworkData,
            lyrics: embeddedLyrics
        )
    }

    private func makeVideo(from url: URL) async throws -> LocalVideo {
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration).seconds
        let metadata = try await asset.load(.commonMetadata)
        let inferred = inferMediaInfo(from: url)
        let filenameStem = cleanFilenameStem(url)
        let metadataTitle = await metadata.text(for: .commonIdentifierTitle)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let metadataArtist = await metadata.text(for: .commonIdentifierArtist)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = metadataTitle.flatMap { $0.isEmpty || $0 == filenameStem ? nil : $0 } ?? inferred.title
        let artist = metadataArtist.flatMap { isUnknownArtist($0) ? nil : $0 } ?? inferred.artist ?? "Unknown Artist"
        return LocalVideo(
            title: title,
            artist: artist,
            duration: duration.isFinite ? duration : 0,
            fileURL: url
        )
    }

    private func loadLibrary() {
        do {
            let data = try Data(contentsOf: try indexURL())
            var decoded = try JSONDecoder().decode([Track].self, from: data)
            for index in decoded.indices {
                decoded[index].fileURL = restoredMediaURL(for: decoded[index].fileURL)
                if decoded[index].addedAt == nil,
                   let attributes = try? fileManager.attributesOfItem(atPath: decoded[index].fileURL.path) {
                    decoded[index].addedAt = attributes[.creationDate] as? Date
                        ?? attributes[.modificationDate] as? Date
                }
            }
            tracks = decoded.filter {
                fileManager.fileExists(atPath: $0.fileURL.path)
                    && !hiddenTrackPaths.contains($0.fileURL.standardizedFileURL.path)
            }
            for index in tracks.indices {
                let inferred = inferMediaInfo(from: tracks[index].fileURL)
                let originalFileTitle = cleanFilenameStem(tracks[index].fileURL)
                     if tracks[index].titleWasEdited != true,
                         (tracks[index].title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                          || tracks[index].title == originalFileTitle) {
                    tracks[index].title = inferred.title
                }
                     if tracks[index].artistWasEdited != true,
                         isUnknownArtist(tracks[index].artist), let artist = inferred.artist {
                    tracks[index].artist = artist
                }
            }
        } catch {
            tracks = []
        }
        if let data = try? Data(contentsOf: try videoIndexURL()),
           var decoded = try? JSONDecoder().decode([LocalVideo].self, from: data) {
            for index in decoded.indices {
                decoded[index].fileURL = restoredMediaURL(for: decoded[index].fileURL)
            }
            videos = decoded.filter { fileManager.fileExists(atPath: $0.fileURL.path) }
            for index in videos.indices {
                let inferred = inferMediaInfo(from: videos[index].fileURL)
                let originalFileTitle = cleanFilenameStem(videos[index].fileURL)
                     if videos[index].titleWasEdited != true,
                         (videos[index].title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                          || videos[index].title == originalFileTitle) {
                    videos[index].title = inferred.title
                }
                     if videos[index].artistWasEdited != true,
                         isUnknownArtist(videos[index].artist), let artist = inferred.artist {
                    videos[index].artist = artist
                }
            }
        }
    }

    private func inferMediaInfo(from url: URL) -> (title: String, artist: String?) {
        var stem = cleanFilenameStem(url)
        stem = stem.replacingOccurrences(of: "_", with: " ")
        stem = stem.replacingOccurrences(of: #"^\s*\d{1,3}[\s._-]+"#, with: "", options: .regularExpression)
        stem = stem.replacingOccurrences(
            of: #"\s*[\[(](?:official\s*)?(?:music\s*)?(?:video|audio|lyrics?|lyric\s*video|mv|hd|4k)[\])]\s*$"#,
            with: "",
            options: [.regularExpression, .caseInsensitive]
        )
        stem = stem.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let separators = [" - ", " – ", " — ", "｜", " | "]
        for separator in separators {
            let parts = stem.components(separatedBy: separator)
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            if parts.count >= 2 {
                return (parts.dropFirst().joined(separator: " - "), parts[0])
            }
        }

        let compactParts = stem.split(separator: "-", maxSplits: 1)
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
        if compactParts.count == 2,
           !compactParts[0].isEmpty, !compactParts[1].isEmpty,
           compactParts[0].count <= 80, compactParts[1].count <= 160 {
            return (compactParts[1], compactParts[0])
        }
        return (stem.isEmpty ? url.deletingPathExtension().lastPathComponent : stem, nil)
    }

    private func restoredMediaURL(for storedURL: URL) -> URL {
        if fileManager.fileExists(atPath: storedURL.path) { return storedURL }
        let filename = storedURL.lastPathComponent
        if let importedFolder = try? audioFolderURL() {
            let importedCandidate = importedFolder.appendingPathComponent(filename)
            if fileManager.fileExists(atPath: importedCandidate.path) { return importedCandidate }
        }
        guard let documents = try? documentsURL() else { return storedURL }
        let directCandidate = documents.appendingPathComponent(filename)
        if fileManager.fileExists(atPath: directCandidate.path) { return directCandidate }
        let match = fileManager.enumerator(
            at: documents,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        )?.compactMap { $0 as? URL }.first { $0.lastPathComponent == filename }
        return match ?? storedURL
    }

    private func cleanFilenameStem(_ url: URL) -> String {
        url.deletingPathExtension().lastPathComponent
            .replacingOccurrences(of: #"\s*\(\d+\)$"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func isUnknownArtist(_ artist: String) -> Bool {
        let normalized = artist.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return normalized.isEmpty || normalized == "unknown artist" || normalized == "未知艺人" || normalized == "فنان غير معروف"
    }

    private func saveLibrary() {
        do {
            let data = try JSONEncoder().encode(tracks)
            try data.write(to: indexURL(), options: .atomic)
            let videoData = try JSONEncoder().encode(videos)
            try videoData.write(to: videoIndexURL(), options: .atomic)
        } catch {
            importError = error.localizedDescription
        }
    }

    private func loadHiddenTrackPaths() {
        guard let data = try? Data(contentsOf: try hiddenTracksURL()),
              let paths = try? JSONDecoder().decode(Set<String>.self, from: data) else { return }
        hiddenTrackPaths = paths
    }

    private func saveHiddenTrackPaths() {
        guard let data = try? JSONEncoder().encode(hiddenTrackPaths) else { return }
        try? data.write(to: hiddenTracksURL(), options: .atomic)
    }

    private func deduplicateTracks() {
        var signatures = Set<String>()
        tracks = tracks.filter { signatures.insert(duplicateSignature(for: $0)).inserted }
        tracks.sort { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        saveLibrary()
    }

    private func containsDuplicate(of track: Track, in collection: [Track]) -> Bool {
        let signature = duplicateSignature(for: track)
        return collection.contains { duplicateSignature(for: $0) == signature }
    }

    private func duplicateSignature(for track: Track) -> String {
        let values = [track.title, track.artist, track.albumName].map {
            $0.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased()
        }
        return values.joined(separator: "|") + "|\(Int(track.duration.rounded()))"
    }

    private func documentsURL() throws -> URL {
        try fileManager.url(
            for: .documentDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
    }

    private func audioFolderURL() throws -> URL {
        let folder = try documentsURL().appendingPathComponent(audioFolderName, isDirectory: true)
        if !fileManager.fileExists(atPath: folder.path) {
            try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        return folder
    }

    private func indexURL() throws -> URL {
        try documentsURL().appendingPathComponent(indexFileName)
    }

    private func videoIndexURL() throws -> URL {
        try documentsURL().appendingPathComponent(videoIndexFileName)
    }

    private func hiddenTracksURL() throws -> URL {
        try documentsURL().appendingPathComponent(hiddenTracksFileName)
    }

    private func uniqueDestination(for source: URL, in folder: URL) -> URL {
        let ext = source.pathExtension.lowercased()
        let baseName = source.deletingPathExtension().lastPathComponent
        var destination = folder.appendingPathComponent(baseName).appendingPathExtension(ext)
        var suffix = 2
        while fileManager.fileExists(atPath: destination.path) {
            destination = folder.appendingPathComponent("\(baseName) \(suffix)").appendingPathExtension(ext)
            suffix += 1
        }
        return destination
    }

    private static func isSupported(_ url: URL) -> Bool {
        !isLyrics(url) && (isAudio(url) || isVideo(url))
    }

    private static func isLyrics(_ url: URL) -> Bool {
        url.pathExtension.lowercased() == "lrc"
    }

    private static func isAudio(_ url: URL) -> Bool {
        let ext = url.pathExtension.lowercased()
        return supportedAudioExtensions.contains(ext)
            || UTType(filenameExtension: ext)?.conforms(to: .audio) == true
    }

    private static func isVideo(_ url: URL) -> Bool {
        let ext = url.pathExtension.lowercased()
        return supportedVideoExtensions.contains(ext)
            || UTType(filenameExtension: ext)?.conforms(to: .movie) == true
    }
}

private extension Array where Element == AVMetadataItem {
    func text(for identifier: AVMetadataIdentifier) async -> String? {
        guard let item = AVMetadataItem.metadataItems(from: self, filteredByIdentifier: identifier).first else {
            return nil
        }
        return try? await item.load(.stringValue)
    }

    func data(for identifier: AVMetadataIdentifier) async -> Data? {
        guard let item = AVMetadataItem.metadataItems(from: self, filteredByIdentifier: identifier).first else {
            return nil
        }
        return try? await item.load(.dataValue)
    }

    func text(containingIdentifier fragment: String) async -> String? {
        guard let item = first(where: { $0.identifier?.rawValue.localizedCaseInsensitiveContains(fragment) == true }) else {
            return nil
        }
        return try? await item.load(.stringValue)
    }
}
