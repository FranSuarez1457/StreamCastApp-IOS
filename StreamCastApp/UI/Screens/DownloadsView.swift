import SwiftUI

struct DownloadsView: View {
    @EnvironmentObject var router: AppRouter
    @StateObject private var manager = DownloadManager.shared
    @State private var itemToDelete: DownloadItem? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Espacio libre: \(DownloadManager.formatBytes(manager.availableStorageBytes()))")
                .font(.caption)
                .foregroundStyle(Color.textSecondary)
                .padding(.horizontal, 16)
                .padding(.top, 8)

            if manager.downloads.isEmpty {
                Spacer()
                VStack(spacing: 10) {
                    Image(systemName: "arrow.down.circle")
                        .font(.system(size: 46))
                        .foregroundStyle(Color.primaryAccentGlow)
                    Text("No tienes descargas guardadas")
                        .foregroundStyle(Color.textSecondary)
                }
                .frame(maxWidth: .infinity)
                Spacer()
            } else {
                List {
                    ForEach(manager.downloads) { item in
                        HStack(spacing: 12) {
                            AsyncImage(url: URL(string: item.posterUrl ?? "")) { phase in
                                switch phase {
                                case .success(let img): img.resizable().scaledToFill()
                                default: Rectangle().fill(Color.darkCardElevated)
                                }
                            }
                            .frame(width: 60, height: 85)
                            .clipShape(RoundedRectangle(cornerRadius: 8))

                            VStack(alignment: .leading, spacing: 4) {
                                Text(item.title)
                                    .font(.subheadline.bold())
                                    .foregroundStyle(Color.textPrimary)
                                if let sub = item.subtext {
                                    Text(sub).font(.caption).foregroundStyle(Color.textSecondary)
                                }

                                switch item.status {
                                case .downloading:
                                    ProgressView(value: item.progressFraction)
                                        .tint(.primaryAccentBright)
                                    Text("Descargando \(Int(item.progressFraction * 100))%")
                                        .font(.caption2)
                                        .foregroundStyle(Color.primaryAccentGlow)
                                case .completed:
                                    Text("Completada • \(DownloadManager.formatBytes(item.totalBytes))")
                                        .font(.caption2)
                                        .foregroundStyle(Color.accentTeal)
                                case .failed:
                                    Text("Error en la descarga")
                                        .font(.caption2)
                                        .foregroundStyle(Color.secondaryAccent)
                                case .paused:
                                    Text("Pausada")
                                        .font(.caption2)
                                        .foregroundStyle(Color.goldYellow)
                                }
                            }

                            Spacer()

                            if item.status == .completed, let url = manager.localFileURL(for: item) {
                                Button {
                                    Task {
                                        let savedPos = await MediaRepository.shared.getSavedPositionMs(mediaId: item.mediaId)
                                        router.launchPlayer(
                                            PlayerLaunchPayload(
                                                videoUrl: url.absoluteString,
                                                title: item.title,
                                                alternativeUrls: [],
                                                posterUrl: item.posterUrl,
                                                mediaId: item.mediaId,
                                                mediaType: MediaItem.normalizeMediaType(item.type),
                                                startPositionMs: savedPos,
                                                seriesImdbId: nil,
                                                seriesTmdbId: MediaItem.extractTmdbId(from: item.mediaId),
                                                seasonNumber: nil,
                                                episodeNumber: nil,
                                                seriesTitle: nil
                                            )
                                        )
                                    }
                                } label: {
                                    Image(systemName: "play.circle.fill")
                                        .font(.title2)
                                        .foregroundStyle(Color.primaryAccentBright)
                                }
                                .buttonStyle(.plain)
                            }

                            Button(role: .destructive) {
                                itemToDelete = item
                            } label: {
                                Image(systemName: "trash")
                                    .foregroundStyle(Color.secondaryAccent)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(8)
                        .amethystCard(cornerRadius: 12)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
        }
        .background(Color.darkBackground)
        .navigationTitle("Descargas")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Eliminar descarga", isPresented: Binding(
            get: { itemToDelete != nil },
            set: { if !$0 { itemToDelete = nil } }
        )) {
            Button("Eliminar", role: .destructive) {
                if let item = itemToDelete {
                    manager.deleteDownload(item)
                }
            }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("Se borrará el archivo local de \(itemToDelete?.title ?? "").")
        }
    }
}
