import Testing
import Foundation
@testable import ForgetNothing

/// A server stand-in that answers from a list and counts what it was asked.
private actor FakeServer: BagPolicyFetching {
    var all: [AirlineBagPolicy] = []
    var pulled: [String: AirlineBagPolicy] = [:]
    /// How many times to answer "still pulling" before answering.
    var pendingAnswers = 0
    var failing = false
    private(set) var listCalls = 0
    private(set) var lookUpCalls: [String] = []

    init(all: [AirlineBagPolicy] = [], pulled: [String: AirlineBagPolicy] = [:], pendingAnswers: Int = 0, failing: Bool = false) {
        self.all = all
        self.pulled = pulled
        self.pendingAnswers = pendingAnswers
        self.failing = failing
    }

    func allPolicies() async throws -> [AirlineBagPolicy] {
        listCalls += 1
        if failing { throw BagPolicyError.unavailable }
        return all
    }

    func policy(for code: String) async throws -> AirlineBagPolicy? {
        lookUpCalls.append(code)
        if failing { throw BagPolicyError.unavailable }
        if pendingAnswers > 0 {
            pendingAnswers -= 1
            return nil
        }
        guard let policy = pulled[code] else { throw BagPolicyError.unavailable }
        return policy
    }
}

private func live(_ code: String, _ name: String, checked: Int, checkedAt: Date = Date(timeIntervalSince1970: 1_797_000_000)) -> AirlineBagPolicy {
    AirlineBagPolicy(code: code, name: name, fare: "Economy", includedPersonalItems: 1, includedCarryOns: 1,
                     includedCheckedBags: checked, url: URL(string: "https://example.com/\(code)")!, checkedAt: checkedAt)
}

@MainActor
struct BagPolicyStoreTests {
    let cacheURL = FileManager.default.temporaryDirectory.appendingPathComponent("policies-\(UUID().uuidString).json")

    @Test func startsWithTheBundledPolicies() {
        let store = BagPolicyStore(fetcher: nil, cacheURL: nil)
        #expect(store.policy(for: "DL") == AirlineBagPolicy.bundled("DL"))
        #expect(store.policy(for: "BA") == nil)
    }

    @Test func withoutAServerAnUnknownAirlineIsUnavailable() async {
        let store = BagPolicyStore(fetcher: nil, cacheURL: nil)
        await store.lookUp("BA")
        #expect(store.lookups["BA"] == .unavailable)
        await store.lookUp("DL") // bundled: still answers
        #expect(store.lookups["DL"] == nil)
    }

    @Test func refreshReplacesTheFallbackAndIsKeptForNextLaunch() async {
        let server = FakeServer(all: [live("DL", "Delta", checked: 1), live("BA", "British Airways", checked: 1)])
        let store = BagPolicyStore(fetcher: server, cacheURL: cacheURL)
        await store.refresh()
        #expect(store.policy(for: "DL")?.includedCheckedBags == 1)
        #expect(store.policy(for: "BA") != nil)
        #expect(store.policy(for: "UA") == AirlineBagPolicy.bundled("UA"))

        let relaunched = BagPolicyStore(fetcher: nil, cacheURL: cacheURL)
        #expect(relaunched.policy(for: "BA")?.name == "British Airways")
        #expect(relaunched.policy(for: "DL")?.includedCheckedBags == 1)
    }

    @Test func refreshesAtMostOnceADay() async {
        let server = FakeServer(all: [live("DL", "Delta", checked: 1)])
        var now = Date(timeIntervalSince1970: 1_797_000_000)
        let store = BagPolicyStore(fetcher: server, cacheURL: cacheURL, now: { now })
        await store.refresh()
        await store.refresh()
        #expect(await server.listCalls == 1)
        now += BagPolicyStore.refreshInterval + 1
        await store.refresh()
        #expect(await server.listCalls == 2)
    }

    @Test func aFailedRefreshKeepsWhatItHad() async {
        let store = BagPolicyStore(fetcher: FakeServer(failing: true), cacheURL: nil)
        await store.refresh()
        #expect(store.policy(for: "DL") == AirlineBagPolicy.bundled("DL"))
    }

    @Test func pickingANewAirlineAsksTheServerOnce() async {
        let server = FakeServer(pulled: ["BA": live("BA", "British Airways", checked: 1)])
        let store = BagPolicyStore(fetcher: server, cacheURL: nil)
        await store.lookUp("BA")
        #expect(store.policy(for: "BA")?.includedCheckedBags == 1)
        #expect(store.lookups["BA"] == nil)
        await store.lookUp("BA") // live now: no second call
        #expect(await server.lookUpCalls == ["BA"])
    }

    @Test func waitsWhileTheServerIsStillPulling() async {
        let server = FakeServer(pulled: ["BA": live("BA", "British Airways", checked: 1)], pendingAnswers: 2)
        let store = BagPolicyStore(fetcher: server, cacheURL: nil, retryDelay: .milliseconds(1))
        await store.lookUp("BA")
        #expect(store.policy(for: "BA") != nil)
        #expect(await server.lookUpCalls.count == 3)
    }

    @Test func anAirlineTheServerCantReadIsUnavailableUntilRetried() async {
        let server = FakeServer()
        let store = BagPolicyStore(fetcher: server, cacheURL: nil)
        await store.lookUp("BA")
        #expect(store.lookups["BA"] == .unavailable)
        await store.lookUp("BA") // not asked again on its own
        #expect(await server.lookUpCalls.count == 1)
        await store.retry("BA")
        #expect(await server.lookUpCalls.count == 2)
    }

    @Test func aBundledAirlineKeepsItsFallbackWhenTheServerFails() async {
        let store = BagPolicyStore(fetcher: FakeServer(failing: true), cacheURL: nil)
        await store.lookUp("DL")
        #expect(store.policy(for: "DL") == AirlineBagPolicy.bundled("DL"))
        #expect(store.lookups["DL"] == nil)
    }

    @Test func decodesTheServersFile() throws {
        let json = """
        {"updatedAt": "2026-12-11T09:00:00.000Z", "policies": [
          {"code": "DL", "name": "Delta", "fare": "Main Cabin, US domestic", "includedPersonalItems": 1,
           "includedCarryOns": 1, "includedCheckedBags": 0, "sourceUrl": "https://www.delta.com/us/en/baggage/overview",
           "sourceQuote": "The first checked bag is $35.", "checkedAt": "2026-12-11T09:00:00.123Z",
           "changedAt": "2026-12-04T09:00:00.000Z"},
          {"code": "XX", "name": "Broken"}
        ]}
        """
        struct File: Decodable { let policies: [Lenient<AirlineBagPolicy>] }
        let policies = try BagPolicyStore.decoder.decode(File.self, from: Data(json.utf8)).policies.compactMap(\.value)
        #expect(policies.map(\.code) == ["DL"])
        #expect(policies.first?.url.host() == "www.delta.com")
        #expect(policies.first?.checkedAt != nil)
    }
}
