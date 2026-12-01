import Foundation
import XCTest
#if SWIFT_PACKAGE
@testable import ShadowingCore
#else
@testable import Shadowing
#endif

final class LibraryStorageTests: XCTestCase {
    private var directory: URL!
    private var storage: LibraryStorage!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        storage = try LibraryStorage(rootDirectory: directory.appendingPathComponent("Library"))
    }

    override func tearDownWithError() throws {
        if let directory { try FileManager.default.removeItem(at: directory) }
    }

    func testSessionTranscriptAndRecordingSurviveReload() throws {
        let source = directory.appendingPathComponent("A conversation.mp3")
        try Data([1, 2, 3]).write(to: source)
        let name = try storage.importAudio(from: source)
        let takeURL = try storage.newRecordingURL()
        try Data([4, 5, 6]).write(to: takeURL)
        var session = PracticeSession(
            title: "A conversation", originalFileName: source.lastPathComponent,
            audioFileName: name, duration: 125
        )
        session.importedAt = Date(timeIntervalSince1970: 1_700_000_000)
        session.transcript = "Hello, world!\nこんにちは。\nLet's practice 🎧"
        session.takes = [VoiceTake(
            fileName: takeURL.lastPathComponent, recordedAt: Date(timeIntervalSince1970: 1_700_000_010),
            duration: 15.25, referenceStartTime: 42.5, referenceRate: 0.75,
            recordedWithReference: true
        )]
        let expected = PracticeLibrary(sessions: [session], selectedSessionID: session.id)
        try storage.save(expected)

        let reopened = try LibraryStorage(rootDirectory: storage.rootDirectory)
        let actual = try reopened.load()
        XCTAssertEqual(actual, expected)
        XCTAssertEqual(actual.selectedSession?.transcript, session.transcript)
        XCTAssertEqual(try Data(contentsOf: reopened.recordingURL(named: takeURL.lastPathComponent)), Data([4, 5, 6]))
    }

    func testImportOwnsACopyAfterOriginalIsDeleted() throws {
        let source = directory.appendingPathComponent("original.mp3")
        let contents = Data([0x49, 0x44, 0x33, 0, 1, 2, 3])
        try contents.write(to: source)
        let name = try storage.importAudio(from: source)
        try FileManager.default.removeItem(at: source)

        XCTAssertEqual(try Data(contentsOf: storage.audioURL(named: name)), contents)
        XCTAssertEqual((name as NSString).pathExtension, "mp3")
    }

    func testRepeatedImportsCannotOverwriteEachOther() throws {
        let source = directory.appendingPathComponent("lesson.mp3")
        try Data([1]).write(to: source)
        let first = try storage.importAudio(from: source)
        try Data([2]).write(to: source)
        let second = try storage.importAudio(from: source)

        XCTAssertNotEqual(first, second)
        XCTAssertEqual(try Data(contentsOf: storage.audioURL(named: first)), Data([1]))
        XCTAssertEqual(try Data(contentsOf: storage.audioURL(named: second)), Data([2]))
    }

    func testMissingImportLeavesNoPartialFile() throws {
        XCTAssertThrowsError(try storage.importAudio(from: directory.appendingPathComponent("missing.mp3")))
        let audioDirectory = storage.rootDirectory.appendingPathComponent("Audio")
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: audioDirectory.path), [])
    }

    func testCorruptLibraryIsReportedAndPreserved() throws {
        let libraryURL = storage.rootDirectory.appendingPathComponent("library.json")
        let corruptData = Data("not a library".utf8)
        try corruptData.write(to: libraryURL)

        XCTAssertThrowsError(try storage.load())
        XCTAssertEqual(try Data(contentsOf: libraryURL), corruptData)
    }

    func testFileNamesCannotEscapeLibraryDirectories() throws {
        for name in ["", ".", "..", "../library.json", "/tmp/escape.mp3", "folder/file.mp3", "folder\\file.m4a"] {
            XCTAssertThrowsError(try storage.audioURL(named: name), name)
            XCTAssertThrowsError(try storage.recordingURL(named: name), name)
        }
    }

    func testDeleteRemovesOnlyTheChosenSessionsFiles() throws {
        let source = directory.appendingPathComponent("original.mp3")
        try Data([1]).write(to: source)
        let removedAudio = try storage.importAudio(from: source)
        let retainedAudio = try storage.importAudio(from: source)
        let takeURL = try storage.newRecordingURL()
        try Data([2]).write(to: takeURL)
        var session = PracticeSession(title: "Remove me", originalFileName: "original.mp3", audioFileName: removedAudio, duration: 10)
        session.takes = [VoiceTake(fileName: takeURL.lastPathComponent, duration: 5, referenceStartTime: 0, referenceRate: 1, recordedWithReference: false)]

        try storage.removeFiles(for: session)
        XCTAssertFalse(FileManager.default.fileExists(atPath: try storage.audioURL(named: removedAudio).path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: takeURL.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: try storage.audioURL(named: retainedAudio).path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: source.path))
        // Retrying cleanup after a partial deletion is safe.
        XCTAssertNoThrow(try storage.removeFiles(for: session))
    }

    func testFailedSaveDoesNotDeleteAudio() throws {
        let source = directory.appendingPathComponent("audio.mp3")
        try Data([1]).write(to: source)
        let name = try storage.importAudio(from: source)
        // A directory where the metadata file belongs forces an actual write failure.
        try FileManager.default.createDirectory(at: storage.rootDirectory.appendingPathComponent("library.json"), withIntermediateDirectories: true)
        XCTAssertThrowsError(try storage.save(PracticeLibrary()))
        XCTAssertTrue(FileManager.default.fileExists(atPath: try storage.audioURL(named: name).path))
    }

    func testNewLibraryStartsEmpty() throws {
        XCTAssertEqual(try storage.load(), PracticeLibrary())
    }
}

