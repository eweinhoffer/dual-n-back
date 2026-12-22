import Foundation
import XCTest
@testable import DualNBackCore

/// Acceptance tests for the failure that would hurt most here: losing or
/// corrupting the saved score history. These run on Linux too
/// (see scripts/check.sh).
final class ScoreHistoryTests: XCTestCase {
    private var folder: URL!
    private var store: StatisticsStore!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("ScoreHistoryTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        store = StatisticsStore(baseDirectory: folder)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    func testSavedHistorySurvivesReopening() throws {
        let sessions = [makeSession(minutesAgo: 10, endN: 2), makeSession(minutesAgo: 5, endN: 3)]
        try store.save(sessions)

        let reopened = try StatisticsStore(baseDirectory: folder).load()

        XCTAssertEqual(reopened.map(\.id), sessions.map(\.id))
        XCTAssertEqual(reopened.last?.endN, 3)
    }

    func testUnreadableHistoryIsKeptInsteadOfOverwritten() throws {
        try store.save([makeSession(minutesAgo: 1, endN: 2)])
        let historyFile = folder.appendingPathComponent("DualNBack/score_history.json")
        let damaged = Data("{ not valid json".utf8)
        try damaged.write(to: historyFile)

        XCTAssertThrowsError(try store.load())
        // The app then starts fresh and saves the next finished session.
        try store.save([makeSession(minutesAgo: 0, endN: 2)])

        let kept = store.unreadableHistoryFiles()
        XCTAssertEqual(kept.count, 1)
        XCTAssertEqual(try Data(contentsOf: XCTUnwrap(kept.first)), damaged)
        XCTAssertEqual(try store.load().count, 1)
    }

    func testImportingTheSameStatsTwiceAddsNoDuplicates() throws {
        let existing = [makeSession(minutesAgo: 30, endN: 2)]
        let other = [makeSession(minutesAgo: 20, endN: 3), makeSession(minutesAgo: 10, endN: 4)]
        let payload = try XCTUnwrap(store.encodeForTransfer(existing + other))
        let incoming = try XCTUnwrap(store.decodeFromTransfer(payload))

        let first = store.merge(existing: existing, incoming: incoming)
        let second = store.merge(existing: first.merged, incoming: incoming)

        XCTAssertEqual(first.newCount, 2)
        XCTAssertEqual(first.duplicateCount, 1)
        XCTAssertEqual(second.newCount, 0)
        XCTAssertEqual(second.merged.map(\.id), first.merged.map(\.id))
        XCTAssertEqual(second.merged.map(\.endN), [2, 3, 4], "Merged history should stay in date order")
    }

    func testTamperedOrForeignImportIsRejected() throws {
        let impossible = makeSession(minutesAgo: 1, endN: 2, visualAccuracy: 150)
        let tampered = try XCTUnwrap(store.encodeForTransfer([impossible]))
        XCTAssertNil(store.decodeFromTransfer(tampered))

        let good = try XCTUnwrap(store.encodeForTransfer([makeSession(minutesAgo: 1, endN: 2)]))
        let foreign = try XCTUnwrap(String(data: good, encoding: .utf8))
            .replacingOccurrences(of: StatsTransferPayload.payloadIdentifier, with: "some.other.app")
        XCTAssertNil(store.decodeFromTransfer(Data(foreign.utf8)))

        XCTAssertNil(store.decodeFromTransfer(Data("hello".utf8)))
    }

    private func makeSession(minutesAgo: Double, endN: Int, visualAccuracy: Double = 80) -> SessionScore {
        let counts = SessionScore.StreamCounts(hits: 4, misses: 1, falsePositives: 0)
        return SessionScore(
            id: UUID(),
            completedAt: Date(timeIntervalSince1970: 1_800_000_000 - minutesAgo * 60),
            startN: 2,
            endN: endN,
            visualAccuracy: visualAccuracy,
            audioAccuracy: 80,
            averageAccuracy: 80,
            visualCounts: counts,
            audioCounts: counts
        )
    }
}
