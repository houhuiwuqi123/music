import CryptoKit
import Foundation

/// Plaza moderation on the device: the block list, report reasons, the signed report a node
/// accepts at POST /api/report (see backend/internal/node/moderation.go) and a word filter.

struct CandyBlockedPeer: Codable, Identifiable, Equatable, Sendable {
    var id: String // peer ID
    var name: String
    var date: Date
}

enum CandyReportReason: String, CaseIterable, Identifiable, Sendable {
    case name, avatar, sexual, harassment, copyright, spam, other
    var id: String { rawValue }
    var titleKey: String { "mod.reason.\(rawValue)" }
}

struct CandyReportBody: Encodable, Sendable {
    var v = 1
    var reporter: String
    var target: String
    var reason: String
    var name: String?
    var title: String?
    var note: String?
    var time: Int64
}

enum CandyModeration {
    static let reportPrefix = "auru-report:"
    static let rulesKey = "candy_rules_accepted_v1"
    static let blockedKey = "candy_blocked_peers"

    static func loadBlocked() -> [CandyBlockedPeer] {
        guard let data = UserDefaults.standard.data(forKey: blockedKey),
              let peers = try? JSONDecoder().decode([CandyBlockedPeer].self, from: data) else { return [] }
        return peers
    }

    static func saveBlocked(_ peers: [CandyBlockedPeer]) {
        if let data = try? JSONEncoder().encode(peers) { UserDefaults.standard.set(data, forKey: blockedKey) }
    }

    static func envelope(_ body: CandyReportBody, key: Curve25519.Signing.PrivateKey) throws -> CandyEnvelope {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.withoutEscapingSlashes]
        let text = String(decoding: try encoder.encode(body), as: UTF8.self)
        let signature = try key.signature(for: Data((reportPrefix + text).utf8))
        return CandyEnvelope(body: text, sig: signature.base64EncodedString(),
            pub: CandyCodec.publicKeyProtobuf(key.publicKey).base64EncodedString())
    }

    /// Sends a report to the node behind the bootstrap host. Throws with the node's message.
    static func send(_ envelope: CandyEnvelope, bootstrap: URL) async throws {
        var components = URLComponents(url: bootstrap, resolvingAgainstBaseURL: false)
        components?.path = "/api/report"
        components?.query = nil
        guard let url = components?.url else { throw URLError(.badURL) }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 15
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(envelope)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        guard (200..<300).contains(http.statusCode) else {
            let message = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["error"] as? String
            throw NSError(domain: "CandyReport", code: http.statusCode,
                          userInfo: [NSLocalizedDescriptionKey: message ?? "HTTP \(http.statusCode)"])
        }
    }

    /// Words a nickname may not contain (checked on this device for our own nickname and for the
    /// names shown on the Plaza; nodes apply their own banned-words.txt on top).
    static let bannedWords: [String] = [
        "fuck", "shit", "bitch", "cunt", "nigger", "nigga", "faggot", "whore", "porn", "rape", "nazi",
        "傻逼", "煞笔", "草泥马", "操你", "肏", "妈逼", "鸡巴", "婊子", "约炮", "色情", "嫖娼", "法轮",
        "كسمك", "شرموط", "قحبة", "منيوك", "زبي", "خول",
    ]

    static func isNameAllowed(_ name: String) -> Bool {
        let folded = name.lowercased().filter { !$0.isWhitespace && $0 != "." && $0 != "_" && $0 != "-" }
        return !bannedWords.contains { folded.contains($0) }
    }
}
