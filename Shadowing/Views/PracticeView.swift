import SwiftUI
import UniformTypeIdentifiers

struct PracticeView: View {
    @ObservedObject var store: PracticeStore
    @Environment(\.openURL) private var openURL
    @State private var showsAudioImporter = false
    @State private var showsLibrary = false
    @State private var importsAfterLibrary = false
    @State private var transcriptSession: PracticeSession?
    @State private var takeToDelete: VoiceTake?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    heading

                    if store.needsSave {
                        HStack {
                            Label("Your changes need saving", systemImage: "externaldrive.badge.exclamationmark")
                                .font(.subheadline)
                            Spacer()
                            Button("Retry saving", action: store.retrySaving).font(.subheadline.bold())
                        }
                        .padding(16)
                        .background(Palette.softAccent, in: RoundedRectangle(cornerRadius: 16))
                    }

                    if let session = store.session {
                        playerCard(session)
                        transcriptCard(session)
                        if !session.takes.isEmpty { recordingsCard(session) }
                        Label("Saved on your device", systemImage: "checkmark.shield")
                            .font(.caption)
                            .foregroundStyle(Palette.muted)
                            .frame(maxWidth: .infinity)
                    } else {
                        emptyState
                        practiceGuide
                    }
                }
                .frame(maxWidth: 680)
                .padding(.horizontal, 20)
                .padding(.top, 18)
                .padding(.bottom, 28)
                .frame(maxWidth: .infinity)
            }
            .background(Palette.background)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if store.session != nil { RecorderDock(store: store) }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    HStack(spacing: 8) {
                        Image(systemName: "waveform").foregroundStyle(Palette.accent)
                        Text("SHADOWING").tracking(2)
                    }
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Palette.ink)
                    .accessibilityLabel("Shadowing")
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button { showsLibrary = true } label: {
                        Image(systemName: "square.stack")
                    }
                    .accessibilityLabel("Practice library")
                    .disabled(store.selectionLocked)

                    Button { showsAudioImporter = true } label: {
                        Image(systemName: "plus.circle.fill")
                    }
                    .accessibilityLabel("Import audio")
                    .disabled(store.selectionLocked || !store.storageAvailable)
                }
            }
            .toolbarBackground(Palette.background, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .navigationBarTitleDisplayMode(.inline)
        }
        .foregroundStyle(Palette.ink)
        .fileImporter(isPresented: $showsAudioImporter, allowedContentTypes: [.audio]) { result in
            switch result {
            case .success(let url): Task { await store.importAudio(from: url) }
            case .failure(let error):
                store.alert = PracticeAlert(title: "Couldn't open the file", message: error.localizedDescription)
            }
        }
        .sheet(isPresented: $showsLibrary, onDismiss: {
            if importsAfterLibrary {
                importsAfterLibrary = false
                showsAudioImporter = true
            }
        }) {
            LibraryView(store: store) {
                importsAfterLibrary = true
                showsLibrary = false
            }
        }
        .sheet(item: $transcriptSession) { session in
            TranscriptEditor(store: store, session: session)
        }
        .alert(item: $store.alert) { alert in
            if alert.offersSettings {
                return Alert(
                    title: Text(alert.title), message: Text(alert.message),
                    primaryButton: .default(Text("Open Settings")) {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    },
                    secondaryButton: .cancel()
                )
            }
            return Alert(title: Text(alert.title), message: Text(alert.message), dismissButton: .default(Text("OK")))
        }
        .confirmationDialog("Delete this recording?", isPresented: Binding(
            get: { takeToDelete != nil },
            set: { if !$0 { takeToDelete = nil } }
        ), titleVisibility: .visible) {
            if let take = takeToDelete {
                Button("Delete recording", role: .destructive) { store.deleteTake(take) }
            }
            Button("Cancel", role: .cancel) { takeToDelete = nil }
        } message: {
            Text("This removes the saved voice take from your device.")
        }
        .overlay {
            if store.isImporting {
                ZStack {
                    Palette.background.opacity(0.8).ignoresSafeArea()
                    ProgressView("Importing audio…")
                        .padding(28)
                        .background(Palette.card, in: RoundedRectangle(cornerRadius: 20))
                }
            }
        }
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Find your rhythm.")
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .foregroundStyle(Palette.ink)
                .accessibilityAddTraits(.isHeader)
            Text("Listen. Follow along. Make it yours.")
                .font(.subheadline)
                .foregroundStyle(Palette.muted)
        }
    }

    private var emptyState: some View {
        Card {
            VStack(spacing: 22) {
                ZStack {
                    Circle().fill(Palette.softAccent).frame(width: 108, height: 108)
                    Image(systemName: "waveform")
                        .font(.system(size: 43, weight: .medium))
                        .foregroundStyle(Palette.accent)
                }
                .padding(.top, 12)
                .accessibilityHidden(true)

                VStack(spacing: 10) {
                    Text("A voice worth practicing.")
                        .font(.title2.weight(.semibold))
                    Text("Bring a podcast, a conversation, or a favorite passage. Start with a short clip.")
                        .font(.body)
                        .foregroundStyle(Palette.muted)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Button { showsAudioImporter = true } label: {
                    Label("Import audio", systemImage: "arrow.down.doc")
                }
                .buttonStyle(FilledButtonStyle())
                .disabled(!store.storageAvailable)

                Text("MP3, M4A & WAV · From the Files app")
                    .font(.caption)
                    .foregroundStyle(Palette.muted)
            }
        }
    }

    private var practiceGuide: some View {
        VStack(alignment: .leading, spacing: 19) {
            guideRow("01", title: "Listen closely", subtitle: "Slow the audio down and catch the details.")
            guideRow("02", title: "Follow the words", subtitle: "Paste a transcript to keep your place.")
            guideRow("03", title: "Make your own take", subtitle: "Record, listen back, and try again.")
        }
        .padding(.horizontal, 6)
    }

    private func guideRow(_ number: String, title: String, subtitle: String) -> some View {
        HStack(alignment: .top, spacing: 15) {
            Text(number)
                .font(.caption.monospaced().weight(.semibold))
                .foregroundStyle(Palette.orange)
                .padding(.top, 4)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(subtitle).font(.subheadline).foregroundStyle(Palette.muted)
            }
        }
    }

    private func playerCard(_ session: PracticeSession) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 21) {
                SectionLabel(number: "01", title: "LISTEN")

                HStack(spacing: 14) {
                    Image(systemName: store.source == .reference ? "waveform" : "mic.fill")
                        .font(.title2)
                        .foregroundStyle(Palette.accent)
                        .frame(width: 56, height: 62)
                        .background(Palette.softAccent, in: RoundedRectangle(cornerRadius: 16))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(session.title)
                            .font(.title3.weight(.semibold))
                            .lineLimit(2)
                            .accessibilityAddTraits(.isHeader)
                        Text(store.sourceTitle)
                            .font(.subheadline)
                            .foregroundStyle(Palette.muted)
                    }
                    Spacer(minLength: 0)
                }

                if !session.takes.isEmpty {
                    HStack(spacing: 8) {
                        sourceButton("Reference", active: store.source == .reference) { store.switchSource(to: .reference) }
                        sourceButton("Your voice", active: store.source != .reference) {
                            if let latest = session.takes.last { store.switchSource(to: .take(latest.id)) }
                        }
                    }
                    .disabled(store.selectionLocked)
                }

                VStack(spacing: 2) {
                    Slider(value: Binding(get: { store.currentTime }, set: { store.seek(to: $0) }),
                           in: 0...max(store.duration, 0.01))
                        .disabled(!store.canPlay)
                        .accessibilityLabel("Playback position")
                        .accessibilityValue("\(PlaybackMath.timeLabel(store.currentTime)) of \(PlaybackMath.timeLabel(store.duration))")
                    HStack {
                        Text(PlaybackMath.timeLabel(store.currentTime))
                        Spacer()
                        Text(PlaybackMath.timeLabel(store.duration))
                    }
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(Palette.muted)
                    .accessibilityHidden(true)
                }

                HStack(spacing: 0) {
                    Button { store.toggleLoop() } label: {
                        Image(systemName: "repeat")
                            .font(.system(size: 19, weight: .medium))
                            .frame(width: 44, height: 44)
                            .background(store.isLooping ? Palette.softAccent : .clear, in: Circle())
                    }
                    .accessibilityLabel("Repeat audio")
                    .accessibilityValue(store.isLooping ? "On" : "Off")
                    Spacer(minLength: 8)
                    Button { store.skip(by: -10) } label: {
                        Image(systemName: "gobackward.10").font(.title2).frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Back 10 seconds")
                    Spacer(minLength: 12)
                    Button(action: store.togglePlayback) {
                        Image(systemName: store.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 24, weight: .semibold))
                            .foregroundStyle(.white)
                            .offset(x: store.isPlaying ? 0 : 2)
                            .frame(width: 68, height: 68)
                            .background(Palette.accentFill, in: Circle())
                    }
                    .accessibilityLabel(store.isPlaying ? "Pause" : "Play")
                    Spacer(minLength: 12)
                    Button { store.skip(by: 10) } label: {
                        Image(systemName: "goforward.10").font(.title2).frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Forward 10 seconds")
                    Spacer(minLength: 8)
                    // Balances the repeat control so the primary transport stays centered.
                    Color.clear.frame(width: 44, height: 44).accessibilityHidden(true)
                }
                .disabled(!store.canPlay || store.isRequestingMicrophone)

                Divider().overlay(Palette.line)
                VStack(alignment: .leading, spacing: 10) {
                    Text("Playback speed").font(.caption).foregroundStyle(Palette.muted)
                    ViewThatFits(in: .horizontal) {
                        speedOptions
                        ScrollView(.horizontal, showsIndicators: false) { speedOptions }
                    }
                    .disabled(store.isRecording)
                }
            }
        }
    }

    private var speedOptions: some View {
        HStack(spacing: 4) {
            ForEach(PlaybackMath.rates, id: \.self) { rate in
                Button { store.setRate(rate) } label: {
                    Text(PlaybackMath.rateLabel(rate))
                        .font(.subheadline.weight(store.rate == rate ? .bold : .medium))
                        .fixedSize()
                        .frame(minWidth: 40, minHeight: 44)
                        .frame(maxWidth: .infinity)
                        .foregroundStyle(store.rate == rate ? Palette.accent : Palette.muted)
                        .background(store.rate == rate ? Palette.softAccent : .clear, in: RoundedRectangle(cornerRadius: 11))
                }
                .accessibilityLabel("\(rate.formatted()) times speed")
                .accessibilityAddTraits(store.rate == rate ? [.isSelected] : [])
            }
        }
        .buttonStyle(.plain)
    }

    private func sourceButton(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .frame(maxWidth: .infinity, minHeight: 44)
                .foregroundStyle(active ? Palette.accent : Palette.muted)
                .background(active ? Palette.softAccent : Palette.background, in: RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(active ? [.isSelected] : [])
    }

    private func transcriptCard(_ session: PracticeSession) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    SectionLabel(number: "02", title: "READ ALONG")
                    Spacer()
                    Button { transcriptSession = session } label: {
                        Label(session.transcript.isEmpty ? "Add" : "Edit", systemImage: "square.and.pencil")
                            .font(.subheadline.weight(.medium))
                            .frame(minHeight: 44)
                    }
                    .disabled(store.selectionLocked)
                    .accessibilityLabel(session.transcript.isEmpty ? "Add transcript" : "Edit transcript")
                }

                if session.transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Give your audio some words.").font(.title3.weight(.medium))
                        Text("Paste your transcript or import a text file. Read along while you listen and record.")
                            .font(.body)
                            .foregroundStyle(Palette.muted)
                    }
                    .padding(.bottom, 4)
                } else {
                    Text(session.transcript)
                        .font(.system(.title3, design: .serif))
                        .lineSpacing(10)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    private func recordingsCard(_ session: PracticeSession) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    SectionLabel(number: "03", title: "YOUR RECORDINGS")
                    Spacer()
                    Text("\(session.takes.count)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(Palette.muted)
                }
                ForEach(Array(session.takes.enumerated()).reversed(), id: \.element.id) { index, take in
                    let selected = store.source == .take(take.id)
                    HStack(spacing: 12) {
                        Button { store.playTake(take) } label: {
                            Image(systemName: selected && store.isPlaying ? "pause.fill" : "play.fill")
                                .font(.subheadline.weight(.semibold))
                                .frame(width: 44, height: 44)
                                .background(Palette.softAccent, in: Circle())
                        }
                        .accessibilityLabel("\(selected && store.isPlaying ? "Pause" : "Play") take \(index + 1)")

                        VStack(alignment: .leading, spacing: 4) {
                            Text("Take \(index + 1)").font(.subheadline.weight(.semibold))
                            Text("\(PlaybackMath.timeLabel(take.duration)) · \(take.recordedAt.formatted(date: .abbreviated, time: .shortened))")
                                .font(.caption)
                                .foregroundStyle(Palette.muted)
                        }
                        Spacer(minLength: 0)
                        Menu {
                            if let url = store.recordingURL(for: take) {
                                ShareLink(item: url) { Label("Share recording", systemImage: "square.and.arrow.up") }
                            }
                            Button(role: .destructive) { takeToDelete = take } label: {
                                Label("Delete recording", systemImage: "trash")
                            }
                        } label: {
                            Image(systemName: "ellipsis").frame(width: 44, height: 44)
                        }
                        .accessibilityLabel("Options for take \(index + 1)")
                    }
                    .disabled(store.selectionLocked)
                }
            }
        }
    }
}

