import SwiftUI

struct LibraryView: View {
    @ObservedObject var store: PracticeStore
    let importAudio: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var sessionToDelete: PracticeSession?
    @State private var sessionToRename: PracticeSession?
    @State private var newTitle = ""
    @State private var showsRename = false

    var body: some View {
        NavigationStack {
            Group {
                if store.sessions.isEmpty {
                    ContentUnavailableView {
                        Label("Your practice library", systemImage: "square.stack")
                    } description: {
                        Text("Each audio file gets its own transcript and voice recordings.")
                    } actions: {
                        Button("Import audio", action: importAudio).buttonStyle(.borderedProminent)
                    }
                } else {
                    List {
                        Section {
                            ForEach(store.sessions) { session in
                                Button {
                                    store.selectSession(session.id)
                                    if store.session?.id == session.id { dismiss() }
                                } label: {
                                    HStack(spacing: 14) {
                                        Image(systemName: "waveform")
                                            .font(.title3)
                                            .foregroundStyle(Palette.accent)
                                            .frame(width: 42, height: 50)
                                            .background(Palette.softAccent, in: RoundedRectangle(cornerRadius: 12))
                                        VStack(alignment: .leading, spacing: 5) {
                                            Text(session.title)
                                                .font(.headline)
                                                .foregroundStyle(Palette.ink)
                                                .lineLimit(2)
                                            Text("\(PlaybackMath.timeLabel(session.duration)) · \(session.takes.count) \(session.takes.count == 1 ? "take" : "takes")")
                                                .font(.caption)
                                                .foregroundStyle(Palette.muted)
                                        }
                                        Spacer(minLength: 4)
                                        if store.session?.id == session.id {
                                            Image(systemName: "checkmark.circle.fill")
                                                .foregroundStyle(Palette.accent)
                                                .accessibilityLabel("Selected")
                                        }
                                    }
                                    .padding(.vertical, 5)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .listRowBackground(Palette.card)
                                .swipeActions(edge: .trailing) {
                                    Button(role: .destructive) { sessionToDelete = session } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                }
                                .contextMenu {
                                    Button {
                                        sessionToRename = session
                                        newTitle = session.title
                                        showsRename = true
                                    } label: {
                                        Label("Rename", systemImage: "pencil")
                                    }
                                    Button(role: .destructive) { sessionToDelete = session } label: {
                                        Label("Delete session", systemImage: "trash")
                                    }
                                }
                            }
                        } footer: {
                            Text("Audio, transcripts, and recordings are saved on this device. Touch and hold a session to rename it.")
                        }
                    }
                    .scrollContentBackground(.hidden)
                }
            }
            .background(Palette.background)
            .navigationTitle("Your library")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    Button(action: importAudio) { Image(systemName: "plus") }
                        .accessibilityLabel("Import audio")
                        .disabled(!store.storageAvailable)
                }
            }
            .confirmationDialog("Delete this session?", isPresented: Binding(
                get: { sessionToDelete != nil },
                set: { if !$0 { sessionToDelete = nil } }
            ), titleVisibility: .visible) {
                if let session = sessionToDelete {
                    Button("Delete session", role: .destructive) { store.deleteSession(session.id) }
                }
                Button("Cancel", role: .cancel) { sessionToDelete = nil }
            } message: {
                Text("This removes the imported audio, transcript, and all recordings for this session.")
            }
            .alert("Rename session", isPresented: $showsRename) {
                TextField("Session title", text: $newTitle)
                Button("Cancel", role: .cancel) {}
                Button("Save") {
                    if let session = sessionToRename { store.renameSession(session.id, to: newTitle) }
                }
                .disabled(newTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .alert(item: $store.alert) { alert in
                Alert(title: Text(alert.title), message: Text(alert.message), dismissButton: .default(Text("OK")))
            }
        }
        .tint(Palette.accent)
    }
}

