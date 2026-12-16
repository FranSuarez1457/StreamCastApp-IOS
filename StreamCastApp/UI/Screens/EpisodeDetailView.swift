import SwiftUI

struct EpisodeDetailView: View {
    let seriesName: String
    let seriesTmdbId: String
    let posterUrl: String?
    let episode: Episode

    @EnvironmentObject var router: AppRouter
    @EnvironmentObject var supabase: SupabaseClient

    @State private var imdbId: String? = nil
    @State private var streams: [StreamOption] = []
    @State private var isLoadingStreams = false
    @State private var showStreamSheet = false
    @State private var statusBanner: String? = nil

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                GeometryReader { geo in
                    AsyncImage(url: URL(string: episode.imageUrl ?? posterUrl ?? "")) { phase in
                        switch phase {
                        case .success(let img): img.resizable().scaledToFill()
                        default: Rectangle().fill(Color.darkCard)
                        }
                    }
                    .frame(width: geo.size.width, height: 220)
                    .clipped()
                }
                .frame(height: 220)

                VStack(alignment: .leading, spacing: 8) {
                    Text(seriesName)
                        .font(.caption.bold())
                        .foregroundStyle(Color.primaryAccentGlow)
                    Text("T\(episode.seasonNumber) • E\(episode.episodeNumber): \(episode.title)")
                        .font(.title3.bold())
                        .foregroundStyle(Color.textPrimary)

                    if let dur = episode.duration {
                        Text(dur)
                            .font(.caption)
                            .foregroundStyle(Color.textSecondary)
                    }

                    Button {
                        Task { await loadStreamsAndShow() }
                    } label: {
                        Label("Reproducir episodio", systemImage: "play.fill")
                            .font(.subheadline.bold())
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color.primaryAccentBright)
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .padding(.top, 6)

                    if let statusBanner {
                        Text(statusBanner)
                            .font(.caption)
                            .foregroundStyle(Color.secondaryAccent)
                    }

                    if let syn = episode.synopsis, !syn.isEmpty {
                        Text(syn)
                            .font(.subheadline)
                            .foregroundStyle(Color.textSecondary)
                            .padding(.top, 6)
                    }
                }
                .padding(.horizontal, 16)
            }
        }
        .background(Color.darkBackground)
        .navigationTitle("T\(episode.seasonNumber) E\(episode.episodeNumber)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                CastDeviceButton()
            }
        }
        .sheet(isPresented: $showStreamSheet) {
            StreamSelectorSheet(
                title: "\(seriesName) - T\(episode.seasonNumber)E\(episode.episodeNumber)",
                streams: streams,
                isLoading: isLoadingStreams,
                onSelect: { option in
                    Task { await playOption(option) }
                }
            )
        }
        .task {
            if let tid = Int(seriesTmdbId) {
                imdbId = try? await TmdbClient.shared.fetchImdbId(tmdbId: tid, isSeries: true)
            }
        }
    }

    /**
     * Abre la hoja selectora de fuentes y busca streams disponibles para la temporada y episodio actuales.
     */
    private func loadStreamsAndShow() async {
        showStreamSheet = true
        isLoadingStreams = true
        streams = await StreamResolverClient.shared.fetchStreams(
            imdbId: imdbId,
            tmdbId: Int(seriesTmdbId),
            isSeries: true,
            season: episode.seasonNumber,
            episode: episode.episodeNumber,
            realDebridKey: supabase.realDebridKey
        )
        isLoadingStreams = false
    }

    /**
     * Resuelve el enlace seleccionado (usando Real-Debrid si es magnet) y lanza el reproductor para el episodio.
     *
     * @param option Fuente StreamOption elegida por el usuario en la hoja de selección.
     */
    private func playOption(_ option: StreamOption) async {
        var finalUrl = option.videoUrl
        if finalUrl.hasPrefix("magnet:") && !option.infoHash.isEmpty {
            do {
                finalUrl = try await StreamResolverClient.shared.resolveTorrentViaRealDebrid(
                    infoHash: option.infoHash,
                    apiKey: supabase.realDebridKey ?? ""
                )
            } catch {
                statusBanner = error.localizedDescription
                return
            }
        }

        let alts = streams.filter { $0.videoUrl.hasPrefix("http") && $0.videoUrl != finalUrl }.prefix(4).map(\.videoUrl)
        let savedPos = await MediaRepository.shared.getSavedPositionMs(
            mediaId: seriesTmdbId,
            season: episode.seasonNumber,
            episode: episode.episodeNumber
        )
        router.launchPlayer(
            PlayerLaunchPayload(
                videoUrl: finalUrl,
                title: "\(seriesName) - T\(episode.seasonNumber)E\(episode.episodeNumber)",
                alternativeUrls: Array(alts),
                posterUrl: posterUrl,
                mediaId: seriesTmdbId,
                mediaType: "serie",
                startPositionMs: savedPos,
                seriesImdbId: imdbId,
                seriesTmdbId: Int(seriesTmdbId),
                seasonNumber: episode.seasonNumber,
                episodeNumber: episode.episodeNumber,
                seriesTitle: seriesName
            )
        )
    }
}
