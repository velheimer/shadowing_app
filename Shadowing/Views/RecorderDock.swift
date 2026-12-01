import SwiftUI

struct RecorderDock: View {
    @ObservedObject var store: PracticeStore

    var body: some View {
        VStack(spacing: 11) {
            if store.isRecording {
                HStack(spacing: 10) {
                    Circle().fill(.red).frame(width: 7, height: 7).accessibilityHidden(true)
                    Text("Recording").font(.subheadline.weight(.medium))
                    liveMeter
                    Text(PlaybackMath.timeLabel(store.recordingTime))
                        .font(.subheadline.monospacedDigit().weight(.semibold))
                        .accessibilityLabel("Recorded \(PlaybackMath.timeLabel(store.recordingTime))")
                }
                Button(action: store.stopRecording) {
                    Label("Stop & save take", systemImage: "stop.fill")
                }
                .buttonStyle(FilledButtonStyle(color: Color(red: 0.72, green: 0.22, blue: 0.18)))
            } else {
                Toggle(isOn: $store.recordWithReference) {
                    Label("Play reference while recording", systemImage: "headphones")
                        .font(.caption)
                        .foregroundStyle(Palette.muted)
                }
                .toggleStyle(.switch)
                .controlSize(.mini)
                .disabled(store.selectionLocked)

                Button {
                    Task { await store.startRecording() }
                } label: {
                    if store.isRequestingMicrophone {
                        HStack(spacing: 10) {
                            ProgressView().tint(.white)
                            Text("Checking microphone…")
                        }
                    } else {
                        Label("Record your voice", systemImage: "mic.fill")
                    }
                }
                .buttonStyle(FilledButtonStyle())
                .disabled(store.selectionLocked || !store.canPlay)

                if store.recordWithReference {
                    Text("Use headphones for a clearer voice recording.")
                        .font(.caption2)
                        .foregroundStyle(Palette.muted)
                }
            }
        }
        .frame(maxWidth: 636)
        .padding(.horizontal, 22)
        .padding(.top, 14)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity)
        .background(.regularMaterial)
        .overlay(alignment: .top) { Rectangle().fill(Palette.line).frame(height: 1) }
    }

    private var liveMeter: some View {
        HStack(spacing: 3) {
            ForEach(Array(store.meterLevels.enumerated()), id: \.offset) { _, level in
                Capsule()
                    .fill(Palette.orange)
                    .frame(maxWidth: 4)
                    .frame(height: max(3, CGFloat(level) * 22))
            }
        }
        .frame(maxWidth: .infinity, minHeight: 24, maxHeight: 24)
        .accessibilityHidden(true)
    }
}

