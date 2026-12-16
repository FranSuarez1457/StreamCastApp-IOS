import SwiftUI

struct StreamSelectorSheet: View {
    let title: String
    let streams: [StreamOption]
    let isLoading: Bool
    let onSelect: (StreamOption) -> Void
    var onDownload: ((StreamOption) -> Void)? = nil

    @State private var selectedFilter = "Todos"
    @Environment(\.dismiss) private var dismiss

    private let filters = ["Todos", "Real-Debrid", "Español", "VOSE", "4K / 1080p", "Peerflix", "Torrentio"]

    /**
     * Filtra las fuentes disponibles según el criterio activo (Real-Debrid, idioma, calidad o proveedor).
     *
     * @return Arreglo de StreamOption que coinciden con el filtro seleccionado.
     */
    private var filteredStreams: [StreamOption] {
        streams.filter { s in
            switch selectedFilter {
            case "Real-Debrid": return s.isRealDebrid
            case "Español": return s.languageBadge.contains("Castellano") || s.languageBadge.contains("Dual") || s.languageBadge.contains("Latino")
            case "VOSE": return s.languageBadge.contains("VOSE")
            case "4K / 1080p": return s.quality.contains("4K") || s.quality.contains("1080p")
            case "Peerflix": return s.addonName == "Peerflix"
            case "Torrentio": return s.addonName == "Torrentio"
            default: return true
            }
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(filters, id: \.self) { filter in
                            Button {
                                selectedFilter = filter
                            } label: {
                                Text(filter)
                                    .font(.caption.bold())
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(selectedFilter == filter ? Color.primaryAccent : Color.darkCard)
                                    .foregroundStyle(.white)
                                    .clipShape(Capsule())
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                }

                if isLoading {
                    Spacer()
                    ProgressView("Buscando fuentes...")
                        .tint(.primaryAccentBright)
                        .foregroundStyle(Color.textSecondary)
                    Spacer()
                } else if filteredStreams.isEmpty {
                    Spacer()
                    Text("No hay fuentes para el filtro seleccionado.")
                        .foregroundStyle(Color.textSecondary)
                    Spacer()
                } else {
                    List {
                        ForEach(filteredStreams) { stream in
                            StreamRowCard(
                                stream: stream,
                                onPlay: {
                                    dismiss()
                                    onSelect(stream)
                                },
                                onDownload: onDownload.map { cb in { cb(stream) } }
                            )
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }
            }
            .background(Color.darkBackground)
            .navigationTitle("Fuentes (\(streams.count))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    CastDeviceButton()
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cerrar") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

private struct StreamRowCard: View {
    let stream: StreamOption
    let onPlay: () -> Void
    let onDownload: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text(stream.quality)
                    .font(.caption2.bold())
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(stream.quality.contains("4K") ? Color.secondaryAccent : Color.primaryAccent)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 5))

                if stream.isRealDebrid {
                    Text("RD+")
                        .font(.caption2.bold())
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color.accentTeal)
                        .foregroundStyle(.black)
                        .clipShape(RoundedRectangle(cornerRadius: 5))
                }

                if !stream.languageBadge.isEmpty {
                    Text(stream.languageBadge)
                        .font(.caption2)
                        .foregroundStyle(Color.goldYellow)
                }

                Spacer()

                if !stream.fileSize.isEmpty {
                    Text(stream.fileSize)
                        .font(.caption2)
                        .foregroundStyle(Color.textSecondary)
                }
            }

            Text(stream.serverName)
                .font(.subheadline.bold())
                .foregroundStyle(Color.textPrimary)
                .lineLimit(1)

            if !stream.description.isEmpty {
                Text(stream.description)
                    .font(.caption)
                    .foregroundStyle(Color.textSecondary)
                    .lineLimit(2)
            }

            HStack {
                Button(action: onPlay) {
                    Label("Reproducir", systemImage: "play.fill")
                        .font(.caption.bold())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(Color.primaryAccentBright)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                if let onDownload, stream.videoUrl.hasPrefix("http") {
                    Button(action: onDownload) {
                        Label("Descargar", systemImage: "arrow.down.circle")
                            .font(.caption.bold())
                            .foregroundStyle(Color.textPrimary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Color.darkCardElevated)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
            }
        }
        .padding(12)
        .amethystCard(cornerRadius: 12)
    }
}
