//
//  TVDetailsServiceTests.swift
//  RemasterTests
//
//  A show's season count (RMSTR-79 AC 2, backend/docs/titles-endpoint.md):
//  TitleService.fetchTVDetails asks GET /titles/tv/{tmdbId}, waits out one 503
//  for its Retry-After and tries again, and gives nil for any failure, so the
//  Seasons screen falls back to seasons 1-12 (AC 3).
//
//  Only the show's TMDB ID is sent: no library contents and nothing about the
//  copy (the request has no query items and no body).
//

import Foundation
import Synchronization
import Testing
@testable import Remaster

@Suite("TitleService.fetchTVDetails")
struct TVDetailsServiceTests {
    @Test("Asks GET /titles/tv/{tmdbId} with nothing but the show's ID")
    func request() async throws {
        let backend = SequencedRemasterService(.success(Self.details(seasonCount: 9)))

        _ = await TitleService(remasterService: backend).fetchTVDetails("60625")

        let call = try #require(backend.calls.first)
        #expect(backend.calls.count == 1)
        #expect(call.path == "/titles/tv/60625")
        #expect(call.httpMethod == "GET")
        #expect(call.queryItems == nil)
    }

    @Test("A 200 gives the show's ID and season count")
    func decodesSeasonCount() async throws {
        let backend = SequencedRemasterService(.success(Self.details(seasonCount: 9)))

        let details = try #require(await TitleService(remasterService: backend).fetchTVDetails("60625"))

        #expect(details.tmdbId == "60625")
        #expect(details.kind == .tv)
        #expect(details.seasonCount == 9)
    }

    @Test("A show TMDB has no season count for still decodes, with no count")
    func nullSeasonCount() async throws {
        let backend = SequencedRemasterService(.success(Data(#"{ "tmdbId": "1", "kind": "tv", "seasonCount": null }"#.utf8)))

        let details = try #require(await TitleService(remasterService: backend).fetchTVDetails("1"))

        #expect(details.seasonCount == nil)
    }

    @Test("A failure gives no details, so the screen falls back", arguments: [
        BackendError.serverError(statusCode: 404, retryAfter: nil),
        .serverError(statusCode: 502, retryAfter: nil),
        .transportError(urlError: URLError(.notConnectedToInternet)),
    ])
    func failureGivesNil(_ error: BackendError) async {
        let backend = SequencedRemasterService(.failure(error))

        #expect(await TitleService(remasterService: backend).fetchTVDetails("60625") == nil)
        #expect(backend.calls.count == 1, "Only a 503 is retried")
    }

    @Test("A body that isn't TV details gives no details")
    func badBodyGivesNil() async {
        let backend = SequencedRemasterService(.success(Data("[]".utf8)))

        #expect(await TitleService(remasterService: backend).fetchTVDetails("60625") == nil)
    }

    @Test("A 503 is retried once after its Retry-After")
    func busyIsRetriedOnce() async throws {
        let backend = SequencedRemasterService(
            .failure(.serverError(statusCode: 503, retryAfter: 1)),
            .success(Self.details(seasonCount: 9))
        )
        let start = ContinuousClock.now

        let details = await TitleService(remasterService: backend).fetchTVDetails("60625")

        #expect(details?.seasonCount == 9)
        #expect(backend.calls.count == 2)
        #expect(ContinuousClock.now - start >= .seconds(1), "The retry didn't wait for Retry-After")
    }

    @Test("A second 503 gives up with no details")
    func busyTwiceGivesNil() async {
        let backend = SequencedRemasterService(
            .failure(.serverError(statusCode: 503, retryAfter: 1)),
            .failure(.serverError(statusCode: 503, retryAfter: 1))
        )

        #expect(await TitleService(remasterService: backend).fetchTVDetails("60625") == nil)
        #expect(backend.calls.count == 2, "It should try exactly twice")
    }

    private static func details(seasonCount: Int) -> Data {
        Data(#"{ "tmdbId": "60625", "kind": "tv", "seasonCount": \#(seasonCount) }"#.utf8)
    }
}

/// Answers backend calls with the given results in order (the last one
/// repeats), and records each call.
nonisolated final class SequencedRemasterService: RemasterServicing, Sendable {
    private let state: Mutex<(results: [Result<Data, BackendError>], calls: [FakeRemasterService.Call])>

    init(_ results: Result<Data, BackendError>...) {
        state = Mutex((results, []))
    }

    var calls: [FakeRemasterService.Call] { state.withLock { $0.calls } }

    func fetchRemaster(_ pathName: String, httpMethod: String, queryItems: [URLQueryItem]?) async throws(BackendError) -> Data {
        let result = state.withLock { state in
            state.calls.append(.init(path: pathName, httpMethod: httpMethod, queryItems: queryItems))
            return state.results.count > 1 ? state.results.removeFirst() : state.results[0]
        }
        return try result.get()
    }
}
