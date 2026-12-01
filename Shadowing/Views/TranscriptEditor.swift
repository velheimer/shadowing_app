import SwiftUI
import UniformTypeIdentifiers

struct TranscriptEditor: View {
    @ObservedObject var store: PracticeStore
    let session: PracticeSession
    @Environment(\.dismiss) private var dismiss
    @State private var text: String
    @State private var showsImporter = false
    @State private var isImporting = false
    @State private var editorAlert: PracticeAlert?

    init(store: PracticeStore, session: PracticeSession) {
        self.store = store
        self.session = session
        _text = State(initialValue: session.transcript)
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(session.title)
                        .font(.title3.weight(.semibold))
                        .lineLimit(2)
                    Text("Paste or type the words from your audio. You can also import a plain text file.")
                        .font(.subheadline)
                        .foregroundStyle(Palette.muted)
                }

                ZStack(alignment: .topLeading) {
                    if text.isEmpty {
                        Text("Your transcript goes here…")
                            .foregroundStyle(Palette.muted)
                            .padding(.horizontal, 17)
                            .padding(.vertical, 20)
                            .allowsHitTesting(false)
                    }
                    TextEditor(text: $text)
                        .font(.body)
                        .lineSpacing(7)
                        .scrollContentBackground(.hidden)
                        .padding(12)
                        .accessibilityLabel("Transcript")
                }
                .frame(maxHeight: .infinity)
                .background(Palette.card, in: RoundedRectangle(cornerRadius: 18))
                .overlay(RoundedRectangle(cornerRadius: 18).stroke(Palette.line))

                HStack {
                    Text("\(text.split(whereSeparator: { $0.isWhitespace }).count) words")
                        .font(.caption)
                        .foregroundStyle(Palette.muted)
                    Spacer()
                    Button { showsImporter = true } label: {
                        Label("Import .txt", systemImage: "doc.text")
                            .font(.subheadline.weight(.medium))
                            .frame(minHeight: 44)
                    }
                    .disabled(isImporting)
                }
            }
            .padding(20)
            .background(Palette.background)
            .foregroundStyle(Palette.ink)
            .navigationTitle("Transcript")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if store.saveTranscript(text, for: session.id) {
                            dismiss()
                        } else {
                            editorAlert = store.alert
                            store.alert = nil
                        }
                    }
                    .fontWeight(.semibold)
                    .disabled(isImporting)
                }
            }
            .fileImporter(isPresented: $showsImporter, allowedContentTypes: [.plainText]) { result in
                switch result {
                case .success(let url):
                    isImporting = true
                    Task {
                        do {
                            text = try await Task.detached(priority: .userInitiated) {
                                let hasAccess = url.startAccessingSecurityScopedResource()
                                defer { if hasAccess { url.stopAccessingSecurityScopedResource() } }
                                var encoding = String.Encoding.utf8
                                return try String(contentsOf: url, usedEncoding: &encoding)
                            }.value
                        } catch {
                            editorAlert = PracticeAlert(title: "Couldn't import transcript", message: error.localizedDescription)
                        }
                        isImporting = false
                    }
                case .failure(let error):
                    editorAlert = PracticeAlert(title: "Couldn't open the file", message: error.localizedDescription)
                }
            }
            .alert(item: $editorAlert) { alert in
                Alert(title: Text(alert.title), message: Text(alert.message), dismissButton: .default(Text("OK")))
            }
            .overlay {
                if isImporting { ProgressView("Reading transcript…").padding().background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14)) }
            }
        }
        .tint(Palette.accent)
        .interactiveDismissDisabled(isImporting)
    }
}

