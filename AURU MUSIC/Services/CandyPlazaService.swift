import Combine
import CoreLocation
import CryptoKit
import Foundation
import Network
import Security
import UIKit

// Candy广场 on the AURU DHT network.
// Only signed listening metadata is published. Keep files empty for gateway compatibility.
struct CandyPlazaListening: Codable, Identifiable, Equatable, Sendable {
    var clientId: String
    var ownerName: String
    var title: String
    var artist: String
    var isPlaying: Bool
    var region: String? = nil
    /// Coarse [latitude, longitude] from the announcing node's GeoIP (0.1°).
    var latitude: Double? = nil
    var longitude: Double? = nil
    var avatar: String? = nil
    var offlineAt: Int64? = nil
    var isOffline: Bool { offlineAt != nil }
    var id: String { clientId }
}

// MARK: - Wire types (see backend/README.md)

struct CandyNodeInfo: Codable, Sendable {
    var peerId: String
    var addrs: [String]? = nil
    var gateway: String? = nil
}

struct CandyEnvelope: Codable, Sendable {
    var body: String
    var sig: String
    var pub: String
}

struct CandyAnnouncedFile: Codable, Sendable {
    var cid: String
    var name: String
    var size: Int64
    var sha256: String
    var kind: String
    var mime: String? = nil
}

struct CandyAnnouncedListening: Codable, Sendable {
    var title: String
    var artist: String
    var isPlaying: Bool
}

struct CandyPlazaBody: Encodable, Sendable {
    var v = 1
    var peerId: String
    var name: String
    var avatar: String? = nil
    var region: String? = nil
    var geo: [Double]? = nil
    var client: String? = nil
    var via: [String]
    var listening: CandyAnnouncedListening? = nil
    var files: [CandyAnnouncedFile]
    var seq: Int64
    var bye: Bool? = nil
}

extension CandyPlazaBody: Decodable {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        v = try c.decode(Int.self, forKey: .v)
        peerId = try c.decode(String.self, forKey: .peerId)
        name = try c.decode(String.self, forKey: .name)
        avatar = try c.decodeIfPresent(String.self, forKey: .avatar)
        region = try c.decodeIfPresent(String.self, forKey: .region)
        geo = try? c.decodeIfPresent([Double].self, forKey: .geo)
        client = try c.decodeIfPresent(String.self, forKey: .client)
        via = try c.decodeIfPresent([String].self, forKey: .via) ?? []
        listening = try c.decodeIfPresent(CandyAnnouncedListening.self, forKey: .listening)
        files = try c.decodeIfPresent([CandyAnnouncedFile].self, forKey: .files) ?? []
        seq = try c.decode(Int64.self, forKey: .seq)
        bye = try c.decodeIfPresent(Bool.self, forKey: .bye)
    }
}

/// A node-verified announcement: the body fields plus the node's offline flag.
struct CandyPlazaEntry: Decodable, Sendable {
    var body: CandyPlazaBody
    var offline: Bool
    private enum Keys: String, CodingKey { case offline }
    init(from decoder: Decoder) throws {
        body = try CandyPlazaBody(from: decoder)
        offline = try decoder.container(keyedBy: Keys.self).decodeIfPresent(Bool.self, forKey: .offline) ?? false
    }
}

private struct CandyGatewayMessage: Codable {
    var type: String
    var id: String? = nil
    var error: String? = nil
    var nonce: String? = nil
    var publicKey: String? = nil
    var signature: String? = nil
    var peerId: String? = nil
    var region: String? = nil
    var node: CandyNodeInfo? = nil
    var envelope: CandyEnvelope? = nil
    var cid: String? = nil
}

private struct CandyGatewayEvent: Decodable {
    var type: String
    var id: String?
    var error: String?
    var nonce: String?
    var peerId: String?
    var region: String?
    var geo: [Double]?
    var node: CandyNodeInfo?
    var entries: [CandyPlazaEntry]?
    var entry: CandyPlazaEntry?
}

// MARK: - Identity and codecs

enum CandyCodec {
    static let signaturePrefix = "auru-plaza:"
    static let authPrefix = "auru-node-auth:"

    /// libp2p peer ID of an Ed25519 key: base58btc(identity multihash(protobuf PublicKey)).
    static func peerID(_ key: Curve25519.Signing.PublicKey) -> String {
        base58(Data([0x00, 0x24]) + publicKeyProtobuf(key))
    }

    static func publicKeyProtobuf(_ key: Curve25519.Signing.PublicKey) -> Data {
        Data([0x08, 0x01, 0x12, 0x20]) + key.rawRepresentation
    }

    /// CIDv1(raw, sha2-256) in base32 ("bafkrei…"), identical to the Go and JS implementations.
    static func cid(sha256Hex: String) -> String? {
        guard sha256Hex.count == 64, sha256Hex.allSatisfy({ $0.isHexDigit && !$0.isUppercase }) else { return nil }
        var bytes: [UInt8] = [0x01, 0x55, 0x12, 0x20]
        var index = sha256Hex.startIndex
        while index < sha256Hex.endIndex {
            let next = sha256Hex.index(index, offsetBy: 2)
            guard let byte = UInt8(sha256Hex[index..<next], radix: 16) else { return nil }
            bytes.append(byte)
            index = next
        }
        return "b" + base32(bytes)
    }

    static func base58(_ data: Data) -> String {
        let alphabet = Array("123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz")
        let bytes = [UInt8](data)
        let zeros = bytes.prefix { $0 == 0 }.count
        var digits: [UInt8] = []
        for byte in bytes {
            var carry = Int(byte)
            for i in digits.indices {
                carry += Int(digits[i]) << 8
                digits[i] = UInt8(carry % 58)
                carry /= 58
            }
            while carry > 0 {
                digits.append(UInt8(carry % 58))
                carry /= 58
            }
        }
        return String(repeating: "1", count: zeros) + String(digits.reversed().map { alphabet[Int($0)] })
    }

    static func base32(_ bytes: [UInt8]) -> String {
        let alphabet = Array("abcdefghijklmnopqrstuvwxyz234567")
        var output = ""
        var buffer = 0
        var bits = 0
        for byte in bytes {
            buffer = (buffer << 8) | Int(byte)
            bits += 8
            while bits >= 5 {
                output.append(alphabet[(buffer >> (bits - 5)) & 31])
                bits -= 5
            }
        }
        if bits > 0 { output.append(alphabet[(buffer << (5 - bits)) & 31]) }
        return output
    }

    static func envelope(_ body: CandyPlazaBody, key: Curve25519.Signing.PrivateKey) throws -> CandyEnvelope {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.withoutEscapingSlashes]
        let text = String(decoding: try encoder.encode(body), as: UTF8.self)
        let signature = try key.signature(for: Data((signaturePrefix + text).utf8))
        return CandyEnvelope(body: text, sig: signature.base64EncodedString(),
            pub: publicKeyProtobuf(key.publicKey).base64EncodedString())
    }

    /// Persistent Ed25519 identity in the Keychain (this device only).
    static func loadIdentity() throws -> Curve25519.Signing.PrivateKey {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "CandyDHTIdentity", kSecAttrAccount as String: "ed25519"]
        var read = query
        read[kSecReturnData as String] = true
        var result: CFTypeRef?
        let status = SecItemCopyMatching(read as CFDictionary, &result)
        if status == errSecSuccess, let data = result as? Data {
            return try Curve25519.Signing.PrivateKey(rawRepresentation: data)
        }
        guard status == errSecItemNotFound else { throw NSError(domain: NSOSStatusErrorDomain, code: Int(status)) }
        let key = Curve25519.Signing.PrivateKey()
        var add = query
        add[kSecValueData as String] = key.rawRepresentation
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let saved = SecItemAdd(add as CFDictionary, nil)
        guard saved == errSecSuccess else { throw NSError(domain: NSOSStatusErrorDomain, code: Int(saved)) }
        return key
    }
}

// MARK: - City location

/// The phone's own city for the plaza map, from an approximate (city-level) Core Location fix.
/// The node can only look up the IP address, and Chinese mobile carriers route many phones
/// through a provincial gateway: the lookup then lands in another city, or only says 中国 and
/// puts the user in the middle of the country. Only reduced accuracy is asked for (Info.plist
/// NSLocationDefaultAccuracyReduced), and coordinates are rounded to 0.1° like the node's.
@MainActor
final class CandyCityLocator: NSObject, CLLocationManagerDelegate {
    struct Place: Equatable {
        var region: String
        var geo: [Double]
    }

    var onUpdate: (@MainActor (Place) -> Void)?
    private(set) var place: Place?
    private let manager = CLLocationManager()
    private let geocoder = CLGeocoder()
    private var resolvedAt: CLLocation?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyReduced
    }

    /// Asks for permission the first time (approximate location only), else refreshes the fix.
    func request() {
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways: manager.requestLocation()
        default: break // denied or restricted: the node's IP lookup is used
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            let status = self.manager.authorizationStatus
            if status == .authorizedWhenInUse || status == .authorizedAlways { self.manager.requestLocation() }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        Task { @MainActor in self.resolve(location) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // No fix this time (indoors, airplane mode…): keep the last city or the IP lookup.
    }

    private func resolve(_ location: CLLocation) {
        // Still in the same city: no need to geocode again.
        if place != nil, let resolvedAt, resolvedAt.distance(from: location) < 5_000 { return }
        guard !geocoder.isGeocoding else { return }
        let geo = [(location.coordinate.latitude * 10).rounded() / 10, (location.coordinate.longitude * 10).rounded() / 10]
        geocoder.reverseGeocodeLocation(location, preferredLocale: Locale(identifier: "zh_CN")) { [weak self] placemarks, _ in
            let mark = placemarks?.first
            let region = mark.flatMap { Self.describe(country: $0.country, isoCode: $0.isoCountryCode,
                province: $0.administrativeArea, city: $0.locality ?? $0.subAdministrativeArea) }
            Task { @MainActor in
                guard let self, let region else { return }
                let place = Place(region: String(region.prefix(64)), geo: geo)
                self.resolvedAt = location
                guard place != self.place else { return }
                self.place = place
                self.onUpdate?(place)
            }
        }
    }

    /// Same wording as the node: 中国 "省份-城市" (广东-深圳, 北京), elsewhere "国家-城市".
    nonisolated static func describe(country: String?, isoCode: String?, province: String?, city: String?) -> String? {
        func clean(_ value: String?) -> String { (value ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
        if isoCode?.uppercased() == "CN" {
            func trim(_ value: String?) -> String {
                var name = clean(value)
                for suffix in ["省", "市"] where name.hasSuffix(suffix) && name.count > suffix.count {
                    name.removeLast(suffix.count)
                }
                return name
            }
            let province = trim(province), city = trim(city)
            if !province.isEmpty && !city.isEmpty && city != province { return "\(province)-\(city)" }
            if !province.isEmpty { return province }
            if !city.isEmpty { return city }
            return clean(country).isEmpty ? nil : clean(country)
        }
        let country = clean(country)
        let detail = clean(city).isEmpty ? clean(province) : clean(city)
        if country.isEmpty { return detail.isEmpty ? nil : detail }
        return detail.isEmpty || detail == country ? country : "\(country)-\(detail)"
    }
}

// MARK: - Service

@MainActor
final class CandyPlazaService: ObservableObject {
    enum ConnectionState: Equatable {
        case connecting, connected, disconnected
        var title: String {
            switch self {
            case .connecting: return L10n.text("pz.connecting")
            case .connected: return L10n.text("pz.online")
            case .disconnected: return L10n.text("pz.offline")
            }
        }
    }

    static let bootstrapURL = URL(string: "https://music.webtrc.eu.cc/api/bootstrap")!
    static let fallbackGateway = "wss://music.webtrc.eu.cc/ws"

    @Published private(set) var connectionState: ConnectionState = .disconnected
    @Published private(set) var listeners: [CandyPlazaListening] = []
    @Published private(set) var sharesListening: Bool
    @Published private(set) var errorMessage: String?
    @Published private(set) var nickname: String
    @Published private(set) var avatar: String?
    @Published private(set) var peerID = ""
    /// People this user blocked; they and their songs never show.
    @Published private(set) var blockedPeers: [CandyBlockedPeer] = CandyModeration.loadBlocked()
    /// The Plaza connects (and publishes anything) only after the community rules were accepted.
    @Published private(set) var rulesAccepted = UserDefaults.standard.bool(forKey: CandyModeration.rulesKey)

    private let userDefaults = UserDefaults.standard
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    private let session = URLSession(configuration: .default)
    private var identity: Curve25519.Signing.PrivateKey?
    private var hasStarted = false

    // Gateway connection
    private var socket: URLSessionWebSocketTask?
    private var node: CandyNodeInfo?
    private var region: String?
    private var geo: [Double]?
    /// The phone's own city (Core Location); preferred over the node's IP lookup when allowed.
    private let cityLocator = CandyCityLocator()
    private var bootstrapNodes: [CandyNodeInfo] = []
    private var nodeIndex = 0
    private var failures = 0
    private var reconnectTask: Task<Void, Never>?
    private var handshakeTimeout: Task<Void, Never>?
    private var timers: [Task<Void, Never>] = []
    private let pathMonitor = NWPathMonitor()
    private var pathSignature = ""
    private var pathSatisfied = true
    private var foregroundObserver: NSObjectProtocol?

    // Plaza state
    private var entries: [String: CandyPlazaEntry] = [:]
    private var offlineSince: [String: Int64] = [:]
    /// Fallback for peers whose announcement has a region but no `geo` (older web pages and
    /// apps, or a node without coordinates): the region name is geocoded once and cached.
    /// An empty array caches "no result" so the name is not looked up again.
    private var regionCoordinates: [String: [Double]] =
        (UserDefaults.standard.dictionary(forKey: "candy_region_geo") as? [String: [Double]]) ?? [:]
    private var regionQueue: [String] = []
    private let regionGeocoder = CLGeocoder()
    private var listeningTrack: Track?
    private var listeningIsPlaying = false
    private var lastSeq: Int64 = 0
    /// Server time minus device time (ms), from the bootstrap response's Date header. Nodes reject
    /// announcements more than 1 min ahead / 5 min behind their clock, so a skewed phone would vanish.
    private var clockOffsetMs: Int64 = 0
    private var didRefreshBootstrap = false
    private var announcedPresence = false
    init() {
        let defaults = UserDefaults.standard
        let initialNickname = defaults.string(forKey: "candy_nickname") ?? "\(L10n.text("pz.guest"))\(Int.random(in: 1000...9999))"
        let initialAvatar = defaults.string(forKey: "candy_avatar")
        let initialSharesListening = defaults.bool(forKey: CandyModeration.rulesKey) && defaults.bool(forKey: "candy_shares_listening")
        var cachedNodes: [CandyNodeInfo] = []
        if let data = defaults.data(forKey: "candy_bootstrap_nodes"),
           let decoded = try? JSONDecoder().decode([CandyNodeInfo].self, from: data) {
            cachedNodes = decoded
        }
        nickname = initialNickname
        avatar = initialAvatar
        sharesListening = initialSharesListening
        bootstrapNodes = cachedNodes
        defaults.set(initialNickname, forKey: "candy_nickname")
        cityLocator.onUpdate = { [weak self] _ in self?.announce() }
    }

    // MARK: Lifecycle

    func start() {
        guard rulesAccepted else { return }
        guard !hasStarted else {
            if connectionState == .disconnected { reconnectNow() }
            return
        }
        do {
            let key = try CandyCodec.loadIdentity()
            identity = key
            peerID = CandyCodec.peerID(key.publicKey)
        } catch {
            errorMessage = L10n.format("pz.err.identity", error.localizedDescription)
            return
        }
        hasStarted = true
        Task { await refreshApprovals() }
        if sharesListening { cityLocator.request() }
        pathMonitor.pathUpdateHandler = { [weak self] path in
            let satisfied = path.status == .satisfied
            let kinds: [NWInterface.InterfaceType] = [.wifi, .cellular, .wiredEthernet, .other]
            let signature = "\(satisfied)|" + kinds.filter { path.usesInterfaceType($0) }.map { "\($0)" }.joined(separator: ",")
            guard let service = self else { return }
            Task { @MainActor in service.pathChanged(satisfied: satisfied, signature: signature) }
        }
        pathMonitor.start(queue: DispatchQueue(label: "candy.path"))
        foregroundObserver = NotificationCenter.default.addObserver(forName: UIApplication.willEnterForegroundNotification,
            object: nil, queue: .main) { [weak self] _ in
            guard let service = self else { return }
            Task { @MainActor in
                guard service.hasStarted else { return }
                if service.sharesListening { service.cityLocator.request() }
                if service.connectionState == .disconnected { service.reconnectNow() } else { service.announce() }
            }
        }
        timers = [
            repeating(seconds: 30) { service in
                Task { await service.refreshApprovals() }
                service.announce()
            },
            repeating(seconds: 25) { service in
                service.socket?.sendPing { error in
                    guard error != nil else { return }
                    Task { @MainActor in service.connectionLost(L10n.text("pz.err.heartbeat")) }
                }
            },
            repeating(seconds: 1) { $0.expireOffline() },
        ]
        openSocket()
    }

    // MARK: Community rules, blocking and reports

    func acceptRules(sharesListening share: Bool) {
        rulesAccepted = true
        userDefaults.set(true, forKey: CandyModeration.rulesKey)
        userDefaults.set(share, forKey: "candy_shares_listening")
        if share != sharesListening {
            sharesListening = share
        }
        start()
        announce()
    }

    func isBlocked(_ peerID: String) -> Bool { blockedPeers.contains { $0.id == peerID } }

    func block(peerID: String, name: String) {
        guard !isBlocked(peerID) else { return }
        blockedPeers.insert(CandyBlockedPeer(id: peerID, name: name, date: Date()), at: 0)
        CandyModeration.saveBlocked(blockedPeers)
        rebuildListeners()
    }

    func unblock(peerID: String) {
        blockedPeers.removeAll { $0.id == peerID }
        CandyModeration.saveBlocked(blockedPeers)
        rebuildListeners()
    }

    /// Reports someone to the node and blocks them on this device right away.
    /// Returns nil when the node accepted the report, otherwise the error to show.
    func report(_ listener: CandyPlazaListening, reason: CandyReportReason) async -> String? {
        block(peerID: listener.clientId, name: listener.ownerName)
        do {
            let key = try identity ?? CandyCodec.loadIdentity()
            let reporter = CandyCodec.peerID(key.publicKey)
            let now = Int64(Date().timeIntervalSince1970 * 1000) + clockOffsetMs
            let song = listener.artist.isEmpty ? listener.title : "\(listener.title) · \(listener.artist)"
            let body = CandyReportBody(reporter: reporter, target: listener.clientId, reason: reason.rawValue,
                name: String(listener.ownerName.prefix(40)), title: String(song.prefix(300)), note: nil, time: now)
            try await CandyModeration.send(try CandyModeration.envelope(body, key: key), bootstrap: Self.bootstrapURL)
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    func stop() {
        hasStarted = false
        timers.forEach { $0.cancel() }
        timers = []
        pathMonitor.cancel()
        if let foregroundObserver { NotificationCenter.default.removeObserver(foregroundObserver) }
        reconnectTask?.cancel()
        reconnectTask = nil
        closeSocket()
        connectionState = .disconnected
        listeners = []
        entries = [:]
    }

    func retryConnection() { reconnectNow() }

    private func repeating(seconds: Double, _ action: @escaping @MainActor (CandyPlazaService) -> Void) -> Task<Void, Never> {
        Task { @MainActor [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000)) } catch { return }
                guard let self, self.hasStarted else { return }
                action(self)
            }
        }
    }

    // MARK: Network changes (Wi-Fi ↔ cellular)

    private func pathChanged(satisfied: Bool, signature: String) {
        let previous = pathSignature
        pathSignature = signature
        pathSatisfied = satisfied
        guard hasStarted, !previous.isEmpty, previous != signature else { return }
        // The old TCP/ICE paths are bound to the previous interface: drop them right away.
        if satisfied {
            reconnectNow()
        } else {
            closeSocket()
            connectionState = .disconnected
            markListenersOffline()
        }
    }

    private func reconnectNow() {
        guard hasStarted else { return }
        reconnectTask?.cancel()
        reconnectTask = nil
        failures = 0
        closeSocket()
        openSocket()
    }

    // MARK: Gateway socket

    private func openSocket() {
        guard hasStarted, socket == nil, pathSatisfied else { return }
        connectionState = .connecting
        Task { @MainActor in
            // Fetch the live node list once per launch (a cached list may name nodes that no longer
            // exist or another deployment), again when empty, and after repeated failures.
            if !self.didRefreshBootstrap || self.bootstrapNodes.isEmpty || self.failures % 3 == 2 {
                await self.refreshBootstrap()
            }
            guard self.hasStarted, self.socket == nil else { return }
            let gateways = self.bootstrapNodes.compactMap(\.gateway).filter { $0.hasPrefix("wss://") }
            let address = gateways.isEmpty ? Self.fallbackGateway : gateways[self.nodeIndex % gateways.count]
            guard let url = URL(string: address) else { return }
            let task = self.session.webSocketTask(with: url)
            task.maximumMessageSize = 4 * 1024 * 1024
            self.socket = task
            task.resume()
            self.handshakeTimeout = Task { @MainActor [weak self, weak task] in
                do { try await Task.sleep(nanoseconds: 15_000_000_000) } catch { return }
                guard let self, let task, self.socket === task, self.connectionState != .connected else { return }
                self.connectionLost(L10n.text("pz.err.handshake"))
            }
            self.receive(from: task)
        }
    }

    private static let httpDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "GMT")
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        return formatter
    }()

    /// Initial node list from a lightweight node's /api/bootstrap, cached for offline starts.
    private func refreshBootstrap() async {
        var request = URLRequest(url: Self.bootstrapURL)
        request.timeoutInterval = 6
        guard let result = try? await session.data(for: request),
              let response = result.1 as? HTTPURLResponse, response.statusCode == 200 else { return }
        let data = result.0
        if let date = response.value(forHTTPHeaderField: "Date"), let server = Self.httpDate.date(from: date) {
            // The header has 1 s resolution; +500 ms centres the error.
            clockOffsetMs = Int64((server.timeIntervalSinceNow) * 1000) + 500
        }
        struct List: Decodable { var nodes: [CandyNodeInfo] }
        guard let list = try? decoder.decode(List.self, from: data), !list.nodes.isEmpty else { return }
        didRefreshBootstrap = true
        // The live list replaces the cache: keeping old entries could pin the app to a node from an
        // earlier deployment, where nobody else is. The cache is only used when this fetch fails.
        if bootstrapNodes.map(\.peerId) != list.nodes.map(\.peerId) { nodeIndex = 0 }
        bootstrapNodes = Array(list.nodes.prefix(16))
        if let encoded = try? encoder.encode(bootstrapNodes) { userDefaults.set(encoded, forKey: "candy_bootstrap_nodes") }
    }

    private func receive(from task: URLSessionWebSocketTask) {
        Task { @MainActor [weak self] in
            while let self, self.socket === task {
                do {
                    let message = try await task.receive()
                    guard self.socket === task else { return }
                    let data: Data
                    switch message {
                    case .string(let text): data = Data(text.utf8)
                    case .data(let payload): data = payload
                    @unknown default: continue
                    }
                    guard let event = try? self.decoder.decode(CandyGatewayEvent.self, from: data) else { continue }
                    self.handle(event)
                } catch {
                    guard self.socket === task else { return }
                    self.connectionLost(error.localizedDescription)
                    return
                }
            }
        }
    }

    private func handle(_ event: CandyGatewayEvent) {
        switch event.type {
        case "challenge":
            guard let nonce = event.nonce, let nodeID = event.node?.peerId, let identity else { return }
            do {
                let signature = try identity.signature(for: Data((CandyCodec.authPrefix + nonce + ":" + nodeID).utf8))
                send(CandyGatewayMessage(type: "hello", publicKey: identity.publicKey.rawRepresentation.base64EncodedString(),
                    signature: signature.base64EncodedString()))
            } catch { connectionLost(L10n.format("pz.err.signLogin", error.localizedDescription)) }
        case "welcome":
            handshakeTimeout?.cancel()
            node = event.node
            region = event.region
            geo = event.geo.flatMap { $0.count == 2 ? $0 : nil }
            if event.peerId != peerID { errorMessage = L10n.text("pz.err.identityMismatch") }
            connectionState = .connected
            failures = 0
            replaceEntries(event.entries ?? [])
            announcedPresence = false
            announce()
        case "plaza": replaceEntries(event.entries ?? [])
        case "plaza-update":
            if let entry = event.entry { upsert(entry) }
        case "plaza-remove":
            if let id = event.peerId {
                entries.removeValue(forKey: id)
                offlineSince.removeValue(forKey: id)
                rebuildListeners()
            }
        case "error":
            if event.id?.hasPrefix("announce") == true, let error = event.error, !error.contains("stale") {
                if error.contains("clock") {
                    // Re-read the server time and try again instead of staying invisible.
                    let before = clockOffsetMs
                    Task { @MainActor [weak self] in
                        guard let self else { return }
                        await self.refreshBootstrap()
                        // Only retry when the correction changed, so a persistent failure cannot loop.
                        if abs(self.clockOffsetMs - before) > 2000 { self.announce() }
                        else { self.errorMessage = L10n.text("pz.err.clock") }
                    }
                } else if error.contains("blocked") {
                    errorMessage = L10n.text("pz.err.blocked")
                } else if error.contains("name is not allowed") {
                    errorMessage = L10n.text("pz.err.nameBlocked")
                } else {
                    errorMessage = L10n.format("pz.err.rejected", error)
                }
            }
        default: break
        }
    }

    private func connectionLost(_ reason: String) {
        guard socket != nil || connectionState != .disconnected else { return }
        closeSocket()
        connectionState = .disconnected
        markListenersOffline()
        failures += 1
        nodeIndex += 1 // rotate to the next bootstrap node
        scheduleReconnect()
    }

    private func closeSocket() {
        handshakeTimeout?.cancel()
        handshakeTimeout = nil
        socket?.cancel(with: .goingAway, reason: nil)
        socket = nil
        node = nil
    }

    private func scheduleReconnect() {
        guard hasStarted, reconnectTask == nil, pathSatisfied else { return }
        let delay = min(30, pow(2, Double(min(failures, 5)) - 1)) * Double.random(in: 0.75...1.25)
        reconnectTask = Task { @MainActor [weak self] in
            do { try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000)) } catch { return }
            guard let self, self.hasStarted else { return }
            self.reconnectTask = nil
            self.openSocket()
        }
    }

    private func send(_ message: CandyGatewayMessage) {
        guard let socket, let data = try? encoder.encode(message) else { return }
        socket.send(.string(String(decoding: data, as: UTF8.self))) { [weak self] error in
            guard error != nil, let service = self else { return }
            Task { @MainActor in
                guard service.socket === socket else { return }
                service.connectionLost(L10n.text("pz.err.sendFailed"))
            }
        }
    }

    // MARK: Plaza entries

    private func replaceEntries(_ list: [CandyPlazaEntry]) {
        entries = [:]
        for entry in list where entry.body.peerId != peerID { entries[entry.body.peerId] = entry }
        offlineSince = offlineSince.filter { entries[$0.key]?.offline == true }
        rebuildListeners()
    }

    private func upsert(_ entry: CandyPlazaEntry) {
        guard entry.body.peerId != peerID else { return }
        if let current = entries[entry.body.peerId], current.body.seq > entry.body.seq { return }
        entries[entry.body.peerId] = entry
        if !entry.offline { offlineSince.removeValue(forKey: entry.body.peerId) }
        rebuildListeners()
    }

    private func rebuildListeners() {
        let now = Int64(Date().timeIntervalSince1970)
        let blocked = Set(blockedPeers.map(\.id))
        listeners = entries.values.compactMap { entry -> CandyPlazaListening? in
            let body = entry.body
            // Only display peers that declared the new rules and send no files.
            guard body.client == "ios-v2", body.files.isEmpty, let song = body.listening,
                  !blocked.contains(body.peerId), CandyModeration.isNameAllowed(body.name),
                  CandyModeration.isNameAllowed(song.title), CandyModeration.isNameAllowed(song.artist) else { return nil }
            let title = song.title
            var offlineAt: Int64?
            if entry.offline {
                offlineAt = offlineSince[body.peerId] ?? now
                offlineSince[body.peerId] = offlineAt
            }
            let geo = body.geo.flatMap { $0.count == 2 && abs($0[0]) <= 90 && abs($0[1]) <= 180 ? $0 : nil }
                ?? body.region.flatMap { regionGeo($0) }
            return CandyPlazaListening(clientId: body.peerId, ownerName: body.name, title: title,
                artist: body.listening?.artist ?? "",
                isPlaying: body.listening?.isPlaying ?? false, region: body.region,
                latitude: geo?[0], longitude: geo?[1], avatar: approvedAvatar(body.avatar, owner: body.peerId),
                offlineAt: offlineAt)
        }.sorted { $0.clientId < $1.clientId }
    }

    private func regionGeo(_ raw: String) -> [Double]? {
        let region = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !region.isEmpty, !["未知", "未知地区", "局域网", "本机"].contains(region) else { return nil }
        if let cached = regionCoordinates[region] { return cached.count == 2 ? cached : nil }
        if !regionQueue.contains(region) {
            regionQueue.append(region)
            geocodeNextRegion()
        }
        return nil
    }

    /// CLGeocoder handles one request at a time, so region names are looked up in turn.
    private func geocodeNextRegion() {
        guard !regionGeocoder.isGeocoding, let region = regionQueue.first else { return }
        regionGeocoder.geocodeAddressString(region) { [weak self] placemarks, error in
            let coordinate = placemarks?.first?.location?.coordinate
            let notFound = (error as? CLError)?.code == .geocodeFoundNoResult
            Task { @MainActor in
                guard let self else { return }
                self.regionQueue.removeAll { $0 == region }
                if let coordinate {
                    // Same 0.1° precision as node-provided geo.
                    self.regionCoordinates[region] = [(coordinate.latitude * 10).rounded() / 10,
                                                      (coordinate.longitude * 10).rounded() / 10]
                } else if notFound {
                    self.regionCoordinates[region] = []
                }
                if coordinate != nil || notFound {
                    self.userDefaults.set(self.regionCoordinates, forKey: "candy_region_geo")
                    self.rebuildListeners()
                }
                // Network errors are not cached; the name is retried on the next rebuild.
                self.geocodeNextRegion()
            }
        }
    }

    private func markListenersOffline() {
        let now = Int64(Date().timeIntervalSince1970)
        for (id, var entry) in entries where !entry.offline {
            entry.offline = true
            entries[id] = entry
            offlineSince[id] = now
        }
        rebuildListeners()
    }

    private func expireOffline() {
        let now = Int64(Date().timeIntervalSince1970)
        let expired = offlineSince.filter { now - $0.value >= 60 }.map(\.key)
        guard !expired.isEmpty else { return }
        for id in expired {
            entries.removeValue(forKey: id)
            offlineSince.removeValue(forKey: id)
        }
        rebuildListeners()
    }

    // MARK: Publishing

    func setSharesListening(_ enabled: Bool) {
        guard rulesAccepted else { return }
        sharesListening = enabled
        userDefaults.set(enabled, forKey: "candy_shares_listening")
        if enabled { cityLocator.request() }
        announce()
    }

    @Published private var approvals: Set<String> = []
    private var approvalsExpire = Date.distantPast
    private static let reviewURL = bootstrapURL.deletingLastPathComponent().appendingPathComponent("avatars")

    private func approvedAvatar(_ photo: String?, owner: String) -> String? {
        guard let photo, !approvals.isEmpty, approvalsExpire > Date(), photo.utf8.count <= 43700 else { return nil }
        let digest = SHA256.hash(data: Data((owner + ":" + photo).utf8)).map { String(format: "%02x", $0) }.joined()
        return approvals.contains(digest) ? photo : nil
    }

    var hasUnapprovedAvatar: Bool {
        avatar != nil && approvedAvatar(avatar, owner: peerID) == nil
    }

    private func refreshApprovals() async {
        let request = URLRequest(url: Self.reviewURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 8)
        let previous = approvals
        if let (data, response) = try? await session.data(for: request),
           (response as? HTTPURLResponse)?.statusCode == 200,
           let keys = try? decoder.decode([String].self, from: data) {
            approvalsExpire = Date().addingTimeInterval(45)
            approvals = Set(keys)
        } else {
            approvals = []
        }
        if previous != approvals {
            rebuildListeners()
            announce()
        }
    }

    private func requestReview(_ photo: String) async throws {
        guard let identity, rulesAccepted else { throw URLError(.userAuthenticationRequired) }
        struct Submission: Encodable { let avatar: String; let time: Int64 }
        struct Receipt: Decodable { let ok: Bool }
        let body = Submission(avatar: photo, time: Int64(Date().timeIntervalSince1970 * 1000) + clockOffsetMs)
        let text = String(decoding: try encoder.encode(body), as: UTF8.self)
        let sig = try identity.signature(for: Data(("auru-avatar-v2:" + text).utf8))
        let envelope = CandyEnvelope(body: text, sig: sig.base64EncodedString(),
            pub: CandyCodec.publicKeyProtobuf(identity.publicKey).base64EncodedString())
        var request = URLRequest(url: Self.reviewURL, timeoutInterval: 12)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try encoder.encode(envelope)
        let (data, response) = try await session.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200,
              try decoder.decode(Receipt.self, from: data).ok else { throw URLError(.badServerResponse) }
    }

    func updateProfile(name: String, image: UIImage?, removeAvatar: Bool) async -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 40 else {
            errorMessage = L10n.text("pz.err.nicknameLength")
            return false
        }
        guard CandyModeration.isNameAllowed(trimmed) else {
            errorMessage = L10n.text("pz.err.nameBlocked")
            return false
        }
        if let image {
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            let renderer = UIGraphicsImageRenderer(size: CGSize(width: 96, height: 96), format: format)
            let thumbnail = renderer.image { _ in image.draw(in: CGRect(x: 0, y: 0, width: 96, height: 96)) }
            guard let data = thumbnail.jpegData(compressionQuality: 0.65), data.count <= 32768 else {
                errorMessage = L10n.text("pz.err.avatarSize")
                return false
            }
            let photo = data.base64EncodedString()
            do {
                try await requestReview(photo)
                avatar = photo
            } catch {
                errorMessage = L10n.text("pz.reviewFailed")
                return false
            }
        } else if removeAvatar { avatar = nil }
        nickname = trimmed
        userDefaults.set(nickname, forKey: "candy_nickname")
        userDefaults.set(avatar, forKey: "candy_avatar")
        announce()
        return true
    }

    func updateListening(track: Track?, isPlaying: Bool) {
        listeningTrack = track
        listeningIsPlaying = isPlaying
        announce()
    }

    /// Signs and sends the plaza announcement (heartbeat every 30 s). Opt-out sends a signed "bye".
    private func announce() {
        guard connectionState == .connected, let identity, let node else { return }
        let visible = rulesAccepted && sharesListening && listeningTrack.map {
            CandyModeration.isNameAllowed($0.title) && CandyModeration.isNameAllowed($0.artist)
        } == true
        guard visible || announcedPresence else { return }
        let via = (node.addrs ?? []).prefix(8).map { $0.contains("/p2p/") ? $0 : "\($0)/p2p/\(node.peerId)" }
        let now = Int64(Date().timeIntervalSince1970 * 1000) + clockOffsetMs
        lastSeq = max(now, lastSeq + 1)
        // City from the phone itself when allowed; otherwise the node's IP lookup.
        let place = cityLocator.place
        var body = CandyPlazaBody(peerId: peerID, name: nickname, avatar: approvedAvatar(avatar, owner: peerID), region: place?.region ?? region,
            geo: visible ? (place?.geo ?? geo) : nil, client: "ios-v2", via: Array(via), files: [], seq: lastSeq)
        if visible, let track = listeningTrack {
            body.listening = CandyAnnouncedListening(title: String(track.title.prefix(300)),
                artist: String(track.artist.prefix(300)), isPlaying: listeningIsPlaying)
        } else {
            body.bye = true
            body.avatar = nil
        }
        do {
            let envelope = try CandyCodec.envelope(body, key: identity)
            send(CandyGatewayMessage(type: "announce", id: "announce-\(lastSeq)", envelope: envelope))
            announcedPresence = visible
        } catch {
            errorMessage = L10n.format("pz.err.sign", error.localizedDescription)
        }
    }

    func dismissError() { errorMessage = nil }
}
