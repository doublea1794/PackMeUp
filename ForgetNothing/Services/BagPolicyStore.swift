import Foundation
import Observation

/// Where live airline bag policies come from: the server in the app, a fake in tests.
protocol BagPolicyFetching: Sendable {
    /// Every policy the server has, each read from the airline's own page within the last week or so.
    func allPolicies() async throws -> [AirlineBagPolicy]
    /// One airline's policy. The server pulls an airline nobody has picked before, once, then keeps
    /// it in its weekly check. Nil while another request is still pulling it.
    func policy(for code: String) async throws -> AirlineBagPolicy?
}

enum BagPolicyError: Error {
    /// The server couldn't read the airline's page (or reached its daily limit). Try again later.
    case unavailable
}

/// The server in `server/` (docs/pro-tier.md, 3h). Only an airline code is ever sent.
struct BagPolicyServer: BagPolicyFetching {
    let endpoint: URL
    var session: URLSession = .shared

    private struct AllResponse: Decodable {
        let policies: [Lenient<AirlineBagPolicy>]
    }

    private struct OneResponse: Decodable {
        let policy: AirlineBagPolicy?
    }

    func allPolicies() async throws -> [AirlineBagPolicy] {
        let (data, response) = try await session.data(from: endpoint)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw BagPolicyError.unavailable }
        return try BagPolicyStore.decoder.decode(AllResponse.self, from: data).policies.compactMap(\.value)
    }

    func policy(for code: String) async throws -> AirlineBagPolicy? {
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(["code": code])
        let (data, response) = try await session.data(for: request)
        switch (response as? HTTPURLResponse)?.statusCode {
        case 200: return try BagPolicyStore.decoder.decode(OneResponse.self, from: data).policy
        case 202: return nil
        default: throw BagPolicyError.unavailable
        }
    }
}

/// Decodes what it can and skips the rest, so one odd policy doesn't drop them all.
struct Lenient<Value: Decodable>: Decodable {
    let value: Value?
    init(from decoder: Decoder) throws {
        value = try? Value(from: decoder)
    }
}

/// The airline bag policies the Pro check uses.
///
/// Starts with the bundled fallback and the last copy fetched (kept in Caches), so the check works
/// offline. Fetches the server's list at most once a day. Picking an airline the list doesn't have
/// asks the server for it, which pulls it once and adds it to the weekly check for everyone.
@MainActor @Observable
final class BagPolicyStore {
    enum Lookup: Equatable {
        case checking
        case unavailable
    }

    private(set) var policies: [String: AirlineBagPolicy]
    /// Airlines being asked for, or that the server couldn't answer for.
    private(set) var lookups: [String: Lookup] = [:]

    static let refreshInterval: TimeInterval = 24 * 60 * 60
    /// While the server is pulling an airline for someone else, ask again this many times.
    static let pendingRetries = 5

    private let fetcher: BagPolicyFetching?
    private let cacheURL: URL?
    private let now: () -> Date
    private let retryDelay: Duration
    private var fetchedAt: Date?

    private struct Cache: Codable {
        var fetchedAt: Date
        var policies: [AirlineBagPolicy]
    }

    init(fetcher: BagPolicyFetching?, cacheURL: URL?, now: @escaping () -> Date = Date.init,
         retryDelay: Duration = .seconds(4)) {
        self.fetcher = fetcher
        self.cacheURL = cacheURL
        self.now = now
        self.retryDelay = retryDelay
        policies = Dictionary(uniqueKeysWithValues: AirlineBagPolicy.bundled.map { ($0.code, $0) })
        if let cacheURL, let data = try? Data(contentsOf: cacheURL),
           let cache = try? Self.decoder.decode(Cache.self, from: data) {
            fetchedAt = cache.fetchedAt
            for policy in cache.policies { policies[policy.code] = policy }
        }
    }

    /// The app's store: the server named by `AirlinePolicyEndpoint` in Info.plist. Without one
    /// (or with `-demoData`), only the bundled policies.
    static func live() -> BagPolicyStore {
        let endpoint = (Bundle.main.object(forInfoDictionaryKey: "AirlinePolicyEndpoint") as? String)
            .flatMap { $0.isEmpty ? nil : URL(string: $0) }
        guard let endpoint, !CommandLine.arguments.contains("-demoData") else {
            return BagPolicyStore(fetcher: nil, cacheURL: nil)
        }
        return BagPolicyStore(
            fetcher: BagPolicyServer(endpoint: endpoint),
            cacheURL: FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
                .appendingPathComponent("airline-policies.json"))
    }

    func policy(for code: String) -> AirlineBagPolicy? {
        policies[code]
    }

    /// Fetches every policy, unless that was done in the last day.
    func refresh(force: Bool = false) async {
        guard let fetcher else { return }
        if !force, let fetchedAt, now().timeIntervalSince(fetchedAt) < Self.refreshInterval { return }
        guard let fetched = try? await fetcher.allPolicies() else { return }
        for policy in fetched { policies[policy.code] = policy }
        fetchedAt = now()
        save()
    }

    /// Makes sure there's a live policy for an airline someone picked. An airline already on the
    /// server's list costs nothing; one that isn't gets pulled once (the server limits these).
    func lookUp(_ code: String) async {
        guard policies[code]?.checkedAt == nil, lookups[code] == nil else { return }
        guard let fetcher else {
            if policies[code] == nil { lookups[code] = .unavailable }
            return
        }
        lookups[code] = .checking
        defer { if lookups[code] == .checking { lookups[code] = nil } }

        for attempt in 0...Self.pendingRetries {
            do {
                if let policy = try await fetcher.policy(for: code) {
                    policies[code] = policy
                    save()
                    return
                }
            } catch {
                break
            }
            if attempt < Self.pendingRetries { try? await Task.sleep(for: retryDelay) }
        }
        // A bundled policy still answers; only an airline with nothing to show is unavailable.
        lookups[code] = policies[code] == nil ? .unavailable : nil
    }

    /// Asks again for an airline the server couldn't answer for.
    func retry(_ code: String) async {
        lookups[code] = nil
        await lookUp(code)
    }

    private func save() {
        guard let cacheURL else { return }
        let live = policies.values.filter { $0.checkedAt != nil }.sorted { $0.code < $1.code }
        let cache = Cache(fetchedAt: fetchedAt ?? .distantPast, policies: live)
        try? Self.encoder.encode(cache).write(to: cacheURL, options: .atomic)
    }

    // The server writes dates with milliseconds ("2026-12-11T09:00:00.000Z").
    nonisolated static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let string = try decoder.singleValueContainer().decode(String.self)
            let withFraction = ISO8601DateFormatter()
            withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = withFraction.date(from: string) ?? ISO8601DateFormatter().date(from: string) { return date }
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Bad date \(string)"))
        }
        return decoder
    }()

    nonisolated static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()
}
