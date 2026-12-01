import Foundation

struct LibraryStorage {
    let rootDirectory: URL
    private let fileManager = FileManager.default

    init(rootDirectory: URL? = nil) throws {
        if let rootDirectory {
            self.rootDirectory = rootDirectory
        } else {
            self.rootDirectory = try FileManager.default.url(
                for: .applicationSupportDirectory, in: .userDomainMask,
                appropriateFor: nil, create: true
            ).appendingPathComponent("Shadowing", isDirectory: true)
        }
        try fileManager.createDirectory(at: audioDirectory, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: recordingsDirectory, withIntermediateDirectories: true)
    }

    private var audioDirectory: URL { rootDirectory.appendingPathComponent("Audio", isDirectory: true) }
    private var recordingsDirectory: URL { rootDirectory.appendingPathComponent("Recordings", isDirectory: true) }
    private var libraryURL: URL { rootDirectory.appendingPathComponent("library.json") }

    func load() throws -> PracticeLibrary {
        guard fileManager.fileExists(atPath: libraryURL.path) else { return PracticeLibrary() }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        // Propagate corrupt-data errors; never silently replace an existing library.
        return try decoder.decode(PracticeLibrary.self, from: Data(contentsOf: libraryURL))
    }

    func save(_ library: PracticeLibrary) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(library).write(to: libraryURL, options: .atomic)
    }

    func importAudio(from source: URL) throws -> String {
        let hasAccess = source.startAccessingSecurityScopedResource()
        defer { if hasAccess { source.stopAccessingSecurityScopedResource() } }

        let ext = source.pathExtension.lowercased()
        let fileName = UUID().uuidString + (ext.isEmpty ? "" : "." + ext)
        let destination = try audioURL(named: fileName)
        do {
            try fileManager.copyItem(at: source, to: destination)
            return fileName
        } catch {
            try? fileManager.removeItem(at: destination)
            throw error
        }
    }

    func audioURL(named name: String) throws -> URL {
        try safeURL(named: name, in: audioDirectory)
    }

    func recordingURL(named name: String) throws -> URL {
        try safeURL(named: name, in: recordingsDirectory)
    }

    func newRecordingURL() throws -> URL {
        try recordingURL(named: UUID().uuidString + ".m4a")
    }

    func removeAudio(named name: String) throws {
        try removeIfPresent(at: audioURL(named: name))
    }

    func removeRecording(named name: String) throws {
        try removeIfPresent(at: recordingURL(named: name))
    }

    func removeFiles(for session: PracticeSession) throws {
        try removeAudio(named: session.audioFileName)
        for take in session.takes {
            try removeRecording(named: take.fileName)
        }
    }

    private func removeIfPresent(at url: URL) throws {
        if fileManager.fileExists(atPath: url.path) {
            try fileManager.removeItem(at: url)
        }
    }

    private func safeURL(named name: String, in directory: URL) throws -> URL {
        guard !name.isEmpty, name != ".", name != "..",
              !name.contains("/"), !name.contains("\\") else {
            throw StorageError.invalidFileName
        }
        return directory.appendingPathComponent(name, isDirectory: false)
    }
}

enum StorageError: LocalizedError {
    case invalidFileName

    var errorDescription: String? {
        "The saved audio file name is invalid."
    }
}

