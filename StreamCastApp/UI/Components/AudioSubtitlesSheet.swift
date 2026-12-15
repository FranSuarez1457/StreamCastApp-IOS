import SwiftUI

struct PlayerTrackOption: Identifiable, Hashable {
    let id: String
    let trackIndex: Int32
    let name: String
    let isSelected: Bool
}

struct AudioSubtitlesSheet: View {
    let audioTracks: [PlayerTrackOption]
    let subtitleTracks: [PlayerTrackOption]
    let onSelectAudio: (PlayerTrackOption) -> Void
    let onSelectSubtitle: (PlayerTrackOption?) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("AUDIO")
                        .font(.caption.bold())
                        .foregroundStyle(Color.primaryAccentGlow)
                    List(audioTracks) { track in
                        Button {
                            onSelectAudio(track)
                            dismiss()
                        } label: {
                            HStack {
                                Text(track.name)
                                    .foregroundStyle(Color.textPrimary)
                                Spacer()
                                if track.isSelected {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(Color.primaryAccentBright)
                                }
                            }
                        }
                        .listRowBackground(Color.darkCard)
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("SUBTÍTULOS")
                        .font(.caption.bold())
                        .foregroundStyle(Color.primaryAccentGlow)
                    List {
                        Button {
                            onSelectSubtitle(nil)
                            dismiss()
                        } label: {
                            HStack {
                                Text("Desactivados")
                                    .foregroundStyle(Color.textPrimary)
                                Spacer()
                                if subtitleTracks.allSatisfy({ !$0.isSelected }) {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(Color.primaryAccentBright)
                                }
                            }
                        }
                        .listRowBackground(Color.darkCard)

                        ForEach(subtitleTracks) { track in
                            Button {
                                onSelectSubtitle(track)
                                dismiss()
                            } label: {
                                HStack {
                                    Text(track.name)
                                        .foregroundStyle(Color.textPrimary)
                                    Spacer()
                                    if track.isSelected {
                                        Image(systemName: "checkmark")
                                            .foregroundStyle(Color.primaryAccentBright)
                                    }
                                }
                            }
                            .listRowBackground(Color.darkCard)
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }
            }
            .padding()
            .background(Color.darkBackground)
            .navigationTitle("Audio y Subtítulos")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cerrar") { dismiss() }
                }
            }
        }
    }
}
