import AVFoundation
import Combine
import Foundation

enum PlaybackSource: Equatable {
    case reference
    case take(UUID)
}

struct PracticeAlert: Identifiable {
    let id = UUID()
    let title: String
    let message: String
    var offersSettings = false
}

@MainActor
final class PracticeStore: NSObject, ObservableObject {
    @Published private(set) var library = PracticeLibrary()
    @Published private(set) var source: PlaybackSource = .reference
    @Published private(set) var isPlaying = false
    @Published private(set) var currentTime: TimeInterval = 0
    @Published private(set) var duration: TimeInterval = 0
    @Published private(set) var rate: Double
    @Published private(set) var isLooping = false
    @Published private(set) var isRecording = false
    @Published private(set) var isRequestingMicrophone = false
    @Published private(set) var recordingTime: TimeInterval = 0
    @Published private(set) var meterLevels = Array(repeating: Float(0), count: 28)
    @Published private(set) var isImporting = false
    @Published private(set) var needsSave = false
    @Published var alert: PracticeAlert?
    @Published var recordWithReference: Bool {
        didSet { UserDefaults.standard.set(recordWithReference, forKey: "recordWithReference") }
    }

    private var storage: LibraryStorage?
    private var player: AVAudioPlayer?
    private var recorder: AVAudioRecorder?
    private var timer: Timer?
    private var referencePosition: TimeInterval = 0
    private var isInBackground = false
    private var pendingRecording: PendingRecording?

    private struct PendingRecording {
        let sessionID: UUID
        let url: URL
        let referenceStartTime: TimeInterval
        let referenceRate: Double
        let withReference: Bool
    }

    var session: PracticeSession? { library.selectedSession }
    var sessions: [PracticeSession] { library.sessions }
    var selectionLocked: Bool { isRecording || isRequestingMicrophone || isImporting }
    var canPlay: Bool { player != nil && duration > 0 }
    var storageAvailable: Bool { storage != nil }

    var sourceTitle: String {
        if case .take(let id) = source,
           let index = session?.takes.firstIndex(where: { $0.id == id }) {
            return "Your voice · Take \(index + 1)"
        }
        return "Reference audio"
    }

    override init() {
        let savedRate = UserDefaults.standard.double(forKey: "playbackRate")
        rate = PlaybackMath.rates.contains(savedRate) ? savedRate : 1
        recordWithReference = UserDefaults.standard.object(forKey: "recordWithReference") as? Bool ?? true
        super.init()
        do {
            let storage = try LibraryStorage()
            var library = try storage.load()
            if library.selectedSession == nil {
                library.selectedSessionID = library.sessions.first?.id
            }
            self.storage = storage
            self.library = library
            loadPlayer(for: .reference)
        } catch {
            report("Couldn't open your library", error: error)
        }

        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(handleInterruption(_:)), name: AVAudioSession.interruptionNotification, object: nil)
        center.addObserver(self, selector: #selector(handleRouteChange(_:)), name: AVAudioSession.routeChangeNotification, object: nil)
        center.addObserver(self, selector: #selector(handleMediaReset), name: AVAudioSession.mediaServicesWereResetNotification, object: nil)
    }

    deinit {
        timer?.invalidate()
        NotificationCenter.default.removeObserver(self)
    }

    func importAudio(from url: URL) async {
        guard !selectionLocked, let storage else { return }
        isImporting = true
        pausePlayback()
        defer { isImporting = false }

        do {
            // File-provider downloads and large copies must not block the interface.
            let imported = try await Task.detached(priority: .userInitiated) {
                let name = try storage.importAudio(from: url)
                do {
                    let audio = try AVAudioPlayer(contentsOf: storage.audioURL(named: name))
                    guard audio.duration.isFinite, audio.duration > 0 else { throw AudioError.unreadableAudio }
                    return (name: name, duration: audio.duration)
                } catch {
                    try? storage.removeAudio(named: name)
                    throw error
                }
            }.value

            let newSession = PracticeSession(
                title: url.deletingPathExtension().lastPathComponent,
                originalFileName: url.lastPathComponent,
                audioFileName: imported.name,
                duration: imported.duration
            )
            var updated = library
            updated.sessions.insert(newSession, at: 0)
            updated.selectedSessionID = newSession.id
            do {
                try commit(updated)
            } catch {
                try? storage.removeAudio(named: imported.name)
                throw error
            }
            referencePosition = 0
            loadPlayer(for: .reference)
        } catch {
            report("Couldn't import audio", error: error, suggestion: "Choose a playable MP3, M4A, or WAV file from Files.")
        }
    }

    func selectSession(_ id: UUID) {
        guard !selectionLocked, session?.id != id,
              library.sessions.contains(where: { $0.id == id }) else { return }
        do {
            var updated = library
            updated.selectedSessionID = id
            try commit(updated)
            referencePosition = 0
            loadPlayer(for: .reference)
        } catch {
            report("Couldn't switch sessions", error: error)
        }
    }

    func renameSession(_ id: UUID, to title: String) {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !selectionLocked, !title.isEmpty,
              let index = library.sessions.firstIndex(where: { $0.id == id }) else { return }
        var updated = library
        updated.sessions[index].title = title
        do { try commit(updated) }
        catch { report("Couldn't rename session", error: error) }
    }

    func deleteSession(_ id: UUID) {
        guard !selectionLocked, let storage,
              let removed = library.sessions.first(where: { $0.id == id }) else { return }
        var updated = library
        updated.sessions.removeAll { $0.id == id }
        let wasSelected = library.selectedSessionID == id
        if wasSelected { updated.selectedSessionID = updated.sessions.first?.id }
        do {
            // Persist removal before deleting files, so a failed save cannot break the library.
            try commit(updated)
            if wasSelected {
                referencePosition = 0
                loadPlayer(for: .reference)
            }
            try storage.removeFiles(for: removed)
        } catch {
            report("Couldn't finish deleting session", error: error)
        }
    }

    @discardableResult
    func saveTranscript(_ text: String, for sessionID: UUID) -> Bool {
        guard let index = library.sessions.firstIndex(where: { $0.id == sessionID }) else { return false }
        var updated = library
        updated.sessions[index].transcript = text
        do {
            try commit(updated)
            return true
        } catch {
            report("Couldn't save transcript", error: error)
            return false
        }
    }

    func switchSource(to newSource: PlaybackSource) {
        guard !selectionLocked, source != newSource else { return }
        if source == .reference { referencePosition = currentTime }
        loadPlayer(for: newSource)
    }

    func togglePlayback() {
        guard canPlay, !isImporting, !isRequestingMicrophone else { return }
        if isPlaying {
            pausePlayback()
        } else {
            do {
                try activateSession(recording: isRecording)
                guard let player else { return }
                if currentTime >= duration - 0.03 { player.currentTime = 0 }
                guard player.play() else { throw AudioError.playbackFailed }
                isPlaying = true
                startTimer()
            } catch {
                report("Couldn't play audio", error: error)
            }
        }
    }

    func seek(to time: TimeInterval) {
        guard let player else { return }
        let position = PlaybackMath.clampedTime(time, duration: duration)
        player.currentTime = position
        currentTime = position
        if source == .reference { referencePosition = position }
    }

    func skip(by seconds: TimeInterval) { seek(to: currentTime + seconds) }

    func setRate(_ newRate: Double) {
        guard !isRecording, PlaybackMath.rates.contains(newRate) else { return }
        rate = newRate
        player?.rate = Float(newRate)
        UserDefaults.standard.set(newRate, forKey: "playbackRate")
    }

    func toggleLoop() {
        isLooping.toggle()
        player?.numberOfLoops = isLooping ? -1 : 0
    }

    func startRecording() async {
        guard !selectionLocked, let sessionID = session?.id, let storage else { return }
        pausePlayback()
        isRequestingMicrophone = true
        defer { isRequestingMicrophone = false }

        let granted = await AVAudioApplication.requestRecordPermission()
        guard granted else {
            alert = PracticeAlert(
                title: "Allow microphone access",
                message: "Enable the microphone for Shadowing in Settings to record your voice.",
                offersSettings: true
            )
            return
        }
        guard !isInBackground, session?.id == sessionID else { return }

        var createdURL: URL?
        do {
            if source != .reference { loadPlayer(for: .reference) }
            guard let player else { throw AudioError.unreadableAudio }
            if currentTime >= duration - 0.03 { seek(to: 0) }
            try activateSession(recording: true)

            let url = try storage.newRecordingURL()
            createdURL = url
            let recorder = try AVAudioRecorder(url: url, settings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: 44_100,
                AVNumberOfChannelsKey: 1,
                AVEncoderBitRateKey: 128_000,
                AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
            ])
            recorder.delegate = self
            recorder.isMeteringEnabled = true
            guard recorder.prepareToRecord(), recorder.record() else { throw AudioError.recordingFailed }
            self.recorder = recorder
            pendingRecording = PendingRecording(
                sessionID: sessionID, url: url, referenceStartTime: player.currentTime,
                referenceRate: rate, withReference: recordWithReference
            )
            recordingTime = 0
            meterLevels = Array(repeating: 0, count: 28)
            isRecording = true

            if recordWithReference {
                guard player.play() else { throw AudioError.playbackFailed }
                isPlaying = true
            }
            startTimer()
        } catch {
            recorder?.delegate = nil
            recorder?.stop()
            recorder = nil
            pendingRecording = nil
            isRecording = false
            pausePlayback()
            if let createdURL { try? storage.removeRecording(named: createdURL.lastPathComponent) }
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            report("Couldn't start recording", error: error)
        }
    }

    func stopRecording() {
        guard let recorder, let pending = pendingRecording else { return }
        let capturedDuration = recorder.currentTime
        // Clear the delegate first: stop() also produces a completion callback.
        recorder.delegate = nil
        recorder.stop()
        self.recorder = nil
        pendingRecording = nil
        isRecording = false
        pausePlayback()
        meterLevels = Array(repeating: 0, count: 28)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)

        do {
            let savedAudio = try AVAudioPlayer(contentsOf: pending.url)
            let length = savedAudio.duration
            guard length.isFinite, length > 0 else { throw AudioError.emptyRecording }
            guard let index = library.sessions.firstIndex(where: { $0.id == pending.sessionID }) else {
                throw AudioError.missingSession
            }
            let take = VoiceTake(
                fileName: pending.url.lastPathComponent, duration: length,
                referenceStartTime: pending.referenceStartTime,
                referenceRate: pending.referenceRate, recordedWithReference: pending.withReference
            )
            var updated = library
            updated.sessions[index].takes.append(take)
            do {
                try commit(updated)
            } catch {
                // Keep a finished take available in memory, and retain its file for a retry.
                library = updated
                needsSave = true
                report("Your recording needs saving", error: error, suggestion: "Your take is available below. Tap Retry saving before closing the app.")
            }
            recordingTime = length
        } catch {
            recordingTime = capturedDuration
            report("Couldn't read the recording", error: error, suggestion: "Try recording again. Any captured file has been kept on this device.")
        }
    }

    func playTake(_ take: VoiceTake) {
        guard !selectionLocked else { return }
        if source != .take(take.id) { switchSource(to: .take(take.id)) }
        togglePlayback()
    }

    func recordingURL(for take: VoiceTake) -> URL? {
        try? storage?.recordingURL(named: take.fileName)
    }

    func deleteTake(_ take: VoiceTake) {
        guard !selectionLocked, let storage,
              let index = library.sessions.firstIndex(where: { $0.id == session?.id }) else { return }
        var updated = library
        updated.sessions[index].takes.removeAll { $0.id == take.id }
        do {
            try commit(updated)
            if source == .take(take.id) { loadPlayer(for: .reference) }
            try storage.removeRecording(named: take.fileName)
        } catch {
            report("Couldn't delete recording", error: error)
        }
    }

    func retrySaving() {
        do { try commit(library) }
        catch { report("Couldn't save changes", error: error) }
    }

    func setInBackground(_ value: Bool) {
        isInBackground = value
        if value {
            stopRecording()
            pausePlayback()
            if needsSave { retrySaving() }
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    private func commit(_ updated: PracticeLibrary) throws {
        guard let storage else { throw AudioError.unavailableStorage }
        try storage.save(updated)
        library = updated
        needsSave = false
    }

    private func loadPlayer(for newSource: PlaybackSource) {
        // Preserve the requested reference position before pausing the previous player.
        let requestedReferencePosition = referencePosition
        pausePlayback()
        player?.delegate = nil
        player?.stop()
        player = nil
        currentTime = 0
        duration = 0
        source = newSource
        guard let session, let storage else { return }
        do {
            let url: URL
            switch newSource {
            case .reference:
                url = try storage.audioURL(named: session.audioFileName)
            case .take(let id):
                guard let take = session.takes.first(where: { $0.id == id }) else { throw AudioError.missingRecording }
                url = try storage.recordingURL(named: take.fileName)
            }
            let player = try AVAudioPlayer(contentsOf: url)
            guard player.duration.isFinite, player.duration > 0 else { throw AudioError.unreadableAudio }
            player.enableRate = true
            player.rate = Float(rate)
            player.numberOfLoops = isLooping ? -1 : 0
            player.delegate = self
            guard player.prepareToPlay() else { throw AudioError.playbackFailed }
            self.player = player
            duration = player.duration
            if newSource == .reference {
                player.currentTime = PlaybackMath.clampedTime(requestedReferencePosition, duration: duration)
                referencePosition = player.currentTime
            }
            currentTime = player.currentTime
        } catch {
            report("Couldn't open audio", error: error)
        }
    }

    private func activateSession(recording: Bool) throws {
        let session = AVAudioSession.sharedInstance()
        if recording {
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetoothHFP])
        } else {
            try session.setCategory(.playback, mode: .spokenAudio)
        }
        try session.setActive(true)
    }

    private func pausePlayback() {
        player?.pause()
        if let player { currentTime = player.currentTime }
        if source == .reference { referencePosition = currentTime }
        isPlaying = false
        stopTimerIfIdle()
    }

    private func startTimer() {
        guard timer == nil else { return }
        let timer = Timer(timeInterval: 0.05, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.updateMetersAndTime() }
        }
        self.timer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func updateMetersAndTime() {
        if isPlaying, let player {
            currentTime = player.currentTime
            if source == .reference { referencePosition = currentTime }
        }
        if isRecording, let recorder {
            recordingTime = recorder.currentTime
            recorder.updateMeters()
            let power = recorder.averagePower(forChannel: 0)
            let level = min(1, max(0, (power + 55) / 55))
            meterLevels.removeFirst()
            meterLevels.append(level)
        }
    }

    private func stopTimerIfIdle() {
        if !isPlaying && !isRecording {
            timer?.invalidate()
            timer = nil
        }
    }

    private func report(_ title: String, error: Error, suggestion: String? = nil) {
        let message = [error.localizedDescription, suggestion].compactMap { $0 }.joined(separator: "\n\n")
        alert = PracticeAlert(title: title, message: message)
    }

    @objc private func handleInterruption(_ notification: Notification) {
        guard let rawValue = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
              AVAudioSession.InterruptionType(rawValue: rawValue) == .began else { return }
        stopRecording()
        pausePlayback()
    }

    @objc private func handleRouteChange(_ notification: Notification) {
        guard let rawValue = notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
              AVAudioSession.RouteChangeReason(rawValue: rawValue) == .oldDeviceUnavailable else { return }
        stopRecording()
        pausePlayback()
    }

    @objc private func handleMediaReset() {
        stopRecording()
        loadPlayer(for: source)
    }
}

extension PracticeStore: AVAudioPlayerDelegate, AVAudioRecorderDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        let identity = ObjectIdentifier(player)
        Task { @MainActor [weak self] in
            guard let self, let current = self.player, ObjectIdentifier(current) == identity else { return }
            self.isPlaying = false
            self.currentTime = self.duration
            if self.source == .reference { self.referencePosition = self.duration }
            self.stopTimerIfIdle()
            if !flag { self.report("Playback stopped", error: AudioError.playbackFailed) }
        }
    }

    nonisolated func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        let identity = ObjectIdentifier(player)
        let message = error?.localizedDescription ?? AudioError.unreadableAudio.localizedDescription
        Task { @MainActor [weak self] in
            guard let self, let current = self.player, ObjectIdentifier(current) == identity else { return }
            self.pausePlayback()
            self.alert = PracticeAlert(title: "Couldn't play audio", message: message)
        }
    }

    nonisolated func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
        let identity = ObjectIdentifier(recorder)
        Task { @MainActor [weak self] in
            guard let self, let current = self.recorder, ObjectIdentifier(current) == identity else { return }
            self.stopRecording()
            if !flag {
                self.alert = PracticeAlert(title: "Recording stopped", message: "The microphone was interrupted. Any playable audio has been kept in your recordings.")
            }
        }
    }

    nonisolated func audioRecorderEncodeErrorDidOccur(_ recorder: AVAudioRecorder, error: Error?) {
        let identity = ObjectIdentifier(recorder)
        let message = error?.localizedDescription ?? AudioError.recordingFailed.localizedDescription
        Task { @MainActor [weak self] in
            guard let self, let current = self.recorder, ObjectIdentifier(current) == identity else { return }
            self.stopRecording()
            self.alert = PracticeAlert(title: "Recording interrupted", message: message)
        }
    }
}

private enum AudioError: LocalizedError {
    case unreadableAudio, playbackFailed, recordingFailed, emptyRecording
    case missingSession, missingRecording, unavailableStorage

    var errorDescription: String? {
        switch self {
        case .unreadableAudio: return "This file doesn't contain playable audio."
        case .playbackFailed: return "Audio playback couldn't start. Check your audio output and try again."
        case .recordingFailed: return "The microphone couldn't start recording. Please try again."
        case .emptyRecording: return "No audio was captured. Record for a little longer and try again."
        case .missingSession: return "The practice session is no longer available."
        case .missingRecording: return "This recording is no longer available."
        case .unavailableStorage: return "Your library isn't available. Reopen the app to try again."
        }
    }
}
