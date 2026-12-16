import SwiftUI

struct MediaDetailView: View {
    let item: MediaItem

    @EnvironmentObject var router: AppRouter
    @EnvironmentObject var supabase: SupabaseClient

    @State private var synopsis: String = ""
    @State private var genres: String = ""
    @State private var year: String = ""
    @State private var runtimeText: String = ""
    @State private var ratingText: String = ""
    @State private var providers: [String] = []
    @State private var recommendations: [MediaItem] = []

    @State private var seasonTitles: [String] = []
    @State private var selectedSeason = 1
    @State private var episodes: [Episode] = []
    @State private var selectedTab = 0 // 0: Episodios / Sugerencias, 1: Sugerencias

    @State private var isFavorite = false
    @State private var isWatched = false
    @State private var imdbId: String? = nil
    @State private var resolvedTmdbId: Int? = nil

    @State private var streams: [StreamOption] = []
    @State private var isLoadingStreams = false
    @State private var showStreamSheet = false
    @State private var showAddToListSheet = false
    @State private var userLists: [UserListRecord] = []
    @State private var statusBanner: String? = nil

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Cabecera Backdrop
                GeometryReader { geo in
                    ZStack(alignment: .bottomLeading) {
                        AsyncImage(url: URL(string: item.backdropUrl ?? item.posterUrl ?? "")) { phase in
                            switch phase {
                            case .success(let img): img.resizable().scaledToFill()
                            default: Rectangle().fill(Color.darkCard)
                            }
                        }
                        .frame(width: geo.size.width, height: 260)
                        .clipped()

                        LinearGradient(
                            colors: [.clear, Color.darkBackground.opacity(0.8), Color.darkBackground],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .frame(width: geo.size.width, height: 260)

                        VStack(alignment: .leading, spacing: 6) {
                            Text(item.title)
                                .font(.title.bold())
                                .foregroundStyle(Color.textPrimary)

                            HStack(spacing: 10) {
                                if !year.isEmpty { Text(year) }
                                if !runtimeText.isEmpty { Text(runtimeText) }
                                if !ratingText.isEmpty {
                                    Text("★ \(ratingText)")
                                        .foregroundStyle(Color.goldYellow)
                                        .bold()
                                }
                            }
                            .font(.caption)
                            .foregroundStyle(Color.textSecondary)

                            if !genres.isEmpty {
                                Text(genres)
                                    .font(.caption)
                                    .foregroundStyle(Color.primaryAccentGlow)
                            }
                        }
                        .padding(16)
                        .frame(width: geo.size.width, alignment: .leading)
                    }
                }
                .frame(height: 260)

                // Botones principales
                HStack(spacing: 10) {
                    Button {
                        Task { await loadStreamsAndShow() }
                    } label: {
                        Label(item.isMovie ? "Reproducir" : "Ver fuentes", systemImage: "play.fill")
                            .font(.subheadline.bold())
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color.primaryAccentBright)
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }

                    Button {
                        Task { await toggleFavorite() }
                    } label: {
                        Image(systemName: isFavorite ? "heart.fill" : "heart")
                            .foregroundStyle(isFavorite ? Color.secondaryAccent : .white)
                            .padding(12)
                            .amethystCard(cornerRadius: 10)
                    }

                    Button {
                        Task { await toggleWatched() }
                    } label: {
                        Image(systemName: isWatched ? "checkmark.circle.fill" : "checkmark.circle")
                            .foregroundStyle(isWatched ? Color.accentTeal : .white)
                            .padding(12)
                            .amethystCard(cornerRadius: 10)
                    }

                    Button {
                        Task {
                            userLists = (try? await supabase.getUserLists()) ?? []
                            showAddToListSheet = true
                        }
                    } label: {
                        Image(systemName: "text.badge.plus")
                            .foregroundStyle(.white)
                            .padding(12)
                            .amethystCard(cornerRadius: 10)
                    }
                }
                .padding(.horizontal, 16)

                if let statusBanner {
                    Text(statusBanner)
                        .font(.caption)
                        .foregroundStyle(Color.accentTeal)
                        .padding(.horizontal, 16)
                }

                // Sinopsis
                if !synopsis.isEmpty {
                    Text(synopsis)
                        .font(.subheadline)
                        .foregroundStyle(Color.textSecondary)
                        .padding(.horizontal, 16)
                }

                // Proveedores en España
                if !providers.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(providers, id: \.self) { prov in
                                Text(prov)
                                    .font(.caption2.bold())
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(Color.darkCardElevated)
                                    .foregroundStyle(Color.textPrimary)
                                    .clipShape(Capsule())
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                }

                // Episodios (si es serie)
                if item.isSeries {
                    VStack(alignment: .leading, spacing: 12) {
                        if !seasonTitles.isEmpty {
                            Picker("Temporada", selection: $selectedSeason) {
                                ForEach(1...seasonTitles.count, id: \.self) { idx in
                                    Text("Temporada \(idx)").tag(idx)
                                }
                            }
                            .pickerStyle(.menu)
                            .padding(.horizontal, 16)
                            .onChange(of: selectedSeason) { newSeason in
                                Task { await loadSeasonEpisodes(newSeason) }
                            }
                        }

                        LazyVStack(spacing: 10) {
                            ForEach(episodes) { ep in
                                EpisodeRowItemView(episode: ep) {
                                    let seriesIdStr = resolvedTmdbId.map(String.init) ?? item.id
                                    router.navigate(to: .episodeDetail(
                                        seriesName: item.title,
                                        seriesTmdbId: seriesIdStr,
                                        posterUrl: item.posterUrl,
                                        episode: ep
                                    ))
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                }

                // Sugerencias
                if !recommendations.isEmpty {
                    MediaHorizontalRow(title: "Sugerencias similares", items: recommendations) { rec in
                        router.navigate(to: .mediaDetail(rec))
                    }
                }
            }
            .padding(.bottom, 30)
        }
        .background(Color.darkBackground)
        .navigationTitle(item.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                CastDeviceButton()
            }
        }
        .sheet(isPresented: $showStreamSheet) {
            StreamSelectorSheet(
                title: item.title,
                streams: streams,
                isLoading: isLoadingStreams,
                onSelect: { option in
                    Task { await playStreamOption(option) }
                },
                onDownload: item.isMovie ? { option in
                    let result = DownloadManager.shared.startDownload(
                        mediaId: item.id,
                        title: item.title,
                        subtext: "\(option.quality) • \(option.languageBadge)",
                        posterUrl: item.posterUrl,
                        videoUrl: option.videoUrl,
                        type: "MOVIE"
                    )
                    switch result {
                    case .success: statusBanner = "Descarga iniciada."
                    case .failure(let err): statusBanner = err.localizedDescription
                    }
                } : nil
            )
        }
        .sheet(isPresented: $showAddToListSheet) {
            NavigationStack {
                List(userLists) { list in
                    Button(list.name) {
                        Task {
                            do {
                                try await supabase.addMediaToList(listId: list.id, item: canonicalItem)
                                showAddToListSheet = false
                                statusBanner = "Añadido a \(list.name)"
                                await ProfileState.shared.loadAll()
                            } catch {
                                showAddToListSheet = false
                                statusBanner = "Error al guardar en \(list.name)."
                            }
                        }
                    }
                    .listRowBackground(Color.darkCard)
                }
                .scrollContentBackground(.hidden)
                .background(Color.darkBackground)
                .navigationTitle("Añadir a lista")
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Cerrar") { showAddToListSheet = false }
                    }
                }
            }
            .presentationDetents([.medium])
        }
        .task(id: item.uniqueIdentityKey) {
            await loadAllDetails()
        }
    }

    /**
     * Construye la versión canónica de MediaItem con el ID TMDB resuelto y tipo normalizado para persistir de forma consistente en Supabase.
     */
    private var canonicalItem: MediaItem {
        let canonicalId = resolvedTmdbId.map(String.init) ?? item.remoteKey
        return MediaItem(
            id: canonicalId,
            title: item.title,
            type: item.isSeries ? "serie" : "movie",
            posterUrl: item.posterUrl,
            backdropUrl: item.backdropUrl ?? item.posterUrl,
            year: year.isEmpty ? item.year : year,
            rating: ratingText.isEmpty ? item.rating : ratingText,
            info: genres.isEmpty ? item.info : genres,
            synopsis: synopsis.isEmpty ? item.synopsis : synopsis,
            link: canonicalId,
            platform: item.platform
        )
    }

    /**
     * Carga en paralelo todos los metadatos de la ficha (detalles TMDB, episodios si es serie, proveedores ES, recomendaciones, IMDb ID y estado favorito/visto).
     */
    private func loadAllDetails() async {
        synopsis = item.synopsis ?? ""
        genres = item.info ?? ""
        year = item.year ?? ""
        ratingText = item.rating ?? ""
        runtimeText = ""
        seasonTitles = []
        episodes = []
        recommendations = []
        providers = []
        imdbId = nil
        statusBanner = nil

        var effectiveTmdbId = item.tmdbId
        if effectiveTmdbId == nil && !item.title.isEmpty {
            if let resolved = await TmdbClient.shared.resolveItemByTitle(title: item.title, isSeries: item.isSeries) {
                effectiveTmdbId = resolved.tmdbId
            }
        }
        resolvedTmdbId = effectiveTmdbId

        if let tmdbId = effectiveTmdbId {
            if item.isSeries {
                if let details = try? await TmdbClient.shared.fetchSeriesFullDetails(tmdbId: tmdbId) {
                    if !details.synopsis.isEmpty { synopsis = details.synopsis }
                    if !details.genres.isEmpty { genres = details.genres }
                    if !details.year.isEmpty { year = details.year }
                    seasonTitles = details.seasonTitles
                    await loadSeasonEpisodes(1)
                }
            } else {
                if let details = try? await TmdbClient.shared.fetchMovieFullDetails(tmdbId: tmdbId) {
                    if !details.synopsis.isEmpty { synopsis = details.synopsis }
                    if !details.genres.isEmpty { genres = details.genres }
                    if !details.year.isEmpty { year = details.year }
                    if details.runtimeMinutes > 0 { runtimeText = "\(details.runtimeMinutes) min" }
                    if !details.rating.isEmpty { ratingText = details.rating }
                }
            }

            async let provs = try? TmdbClient.shared.fetchWatchProviders(tmdbId: tmdbId, isSeries: item.isSeries)
            async let recs = try? TmdbClient.shared.getRecommendations(tmdbId: tmdbId, isSeries: item.isSeries)
            async let imdb = try? TmdbClient.shared.fetchImdbId(tmdbId: tmdbId, isSeries: item.isSeries)

            providers = (await provs) ?? []
            recommendations = (await recs) ?? []
            imdbId = await imdb
        }

        async let favs = try? supabase.getFavorites()
        async let watched = try? supabase.getWatched()

        let currentCanonical = canonicalItem
        isFavorite = ((await favs) ?? []).contains { $0.matches(item) || $0.matches(currentCanonical) }
        isWatched = ((await watched) ?? []).contains { $0.matches(item) || $0.matches(currentCanonical) }
    }

    /**
     * Descarga desde TMDB el listado de episodios correspondiente a la temporada seleccionada.
     *
     * @param season Número de temporada a cargar.
     */
    private func loadSeasonEpisodes(_ season: Int) async {
        guard let tmdbId = resolvedTmdbId ?? item.tmdbId else { return }
        episodes = (try? await TmdbClient.shared.fetchSeasonEpisodes(tmdbId: tmdbId, seasonNumber: season)) ?? []
    }

    /**
     * Reproduce directamente el archivo local si el título está descargado offline; si no, abre el selector y busca fuentes online.
     */
    private func loadStreamsAndShow() async {
        // Si ya está descargada offline, reproducir directamente desde el último minuto guardado
        if let localDownload = DownloadManager.shared.isDownloaded(mediaId: item.id),
           let localURL = DownloadManager.shared.localFileURL(for: localDownload) {
            let canonicalId = resolvedTmdbId.map(String.init) ?? item.remoteKey
            let savedPos = await MediaRepository.shared.getSavedPositionMs(mediaId: canonicalId)
            router.launchPlayer(
                PlayerLaunchPayload(
                    videoUrl: localURL.absoluteString,
                    title: item.title,
                    alternativeUrls: [],
                    posterUrl: item.posterUrl,
                    mediaId: canonicalId,
                    mediaType: item.isSeries ? "serie" : "movie",
                    startPositionMs: savedPos,
                    seriesImdbId: imdbId,
                    seriesTmdbId: resolvedTmdbId ?? item.tmdbId,
                    seasonNumber: nil,
                    episodeNumber: nil,
                    seriesTitle: nil
                )
            )
            return
        }

        showStreamSheet = true
        isLoadingStreams = true
        streams = await StreamResolverClient.shared.fetchStreams(
            imdbId: imdbId,
            tmdbId: resolvedTmdbId ?? item.tmdbId,
            isSeries: item.isSeries,
            season: selectedSeason,
            episode: 1,
            realDebridKey: supabase.realDebridKey
        )
        isLoadingStreams = false
    }

    /**
     * Resuelve la URL final de la fuente elegida (vía Real-Debrid si es magnet), recupera la última posición guardada y lanza PlayerView.
     *
     * @param option Opción StreamOption seleccionada por el usuario.
     */
    private func playStreamOption(_ option: StreamOption) async {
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

        let canonicalId = resolvedTmdbId.map(String.init) ?? item.remoteKey
        let alts = streams.filter { $0.videoUrl.hasPrefix("http") && $0.videoUrl != finalUrl }.prefix(4).map(\.videoUrl)
        let savedPos = await MediaRepository.shared.getSavedPositionMs(
            mediaId: canonicalId,
            season: item.isSeries ? selectedSeason : nil,
            episode: item.isSeries ? 1 : nil
        )

        router.launchPlayer(
            PlayerLaunchPayload(
                videoUrl: finalUrl,
                title: item.title,
                alternativeUrls: Array(alts),
                posterUrl: item.posterUrl,
                mediaId: canonicalId,
                mediaType: item.isSeries ? "serie" : "movie",
                startPositionMs: savedPos,
                seriesImdbId: imdbId,
                seriesTmdbId: resolvedTmdbId ?? item.tmdbId,
                seasonNumber: item.isSeries ? selectedSeason : nil,
                episodeNumber: item.isSeries ? 1 : nil,
                seriesTitle: item.isSeries ? item.title : nil
            )
        )
    }

    /**
     * Alterna el estado de favorito del título actual y sincroniza el cambio en la tabla favorites de Supabase.
     */
    private func toggleFavorite() async {
        let targetState = !isFavorite
        let targetItem = canonicalItem
        isFavorite = targetState
        do {
            if targetState {
                try await supabase.addFavorite(targetItem)
                if !ProfileState.shared.savedList.contains(where: { $0.matches(targetItem) }) {
                    ProfileState.shared.savedList.insert(targetItem, at: 0)
                }
                statusBanner = "Añadido a Mi Lista"
            } else {
                try await supabase.removeFavorite(mediaId: item.remoteKey, title: item.title)
                if targetItem.remoteKey != item.remoteKey {
                    try? await supabase.removeFavorite(mediaId: targetItem.remoteKey, title: item.title)
                }
                ProfileState.shared.savedList.removeAll { $0.matches(item) || $0.matches(targetItem) }
                statusBanner = "Eliminado de Mi Lista"
            }
        } catch {
            isFavorite = !targetState
            statusBanner = "No se pudo sincronizar con Supabase."
        }
    }

    /**
     * Alterna el estado de visto del título actual sincronizándolo en almacenamiento local por cuenta y en Supabase.
     */
    private func toggleWatched() async {
        let targetState = !isWatched
        let targetItem = canonicalItem
        isWatched = targetState
        do {
            if targetState {
                try await MediaRepository.shared.markAsWatched(item: targetItem)
                if !ProfileState.shared.watchedList.contains(where: { $0.matches(targetItem) }) {
                    ProfileState.shared.watchedList.insert(targetItem, at: 0)
                }
                await HomeState.shared.refreshContinueWatching()
                statusBanner = "Marcado como visto"
            } else {
                try await supabase.removeWatched(mediaId: item.remoteKey, title: item.title)
                if targetItem.remoteKey != item.remoteKey {
                    try? await supabase.removeWatched(mediaId: targetItem.remoteKey, title: item.title)
                }
                ProfileState.shared.watchedList.removeAll { $0.matches(item) || $0.matches(targetItem) }
                statusBanner = "Quitado de vistos"
            }
        } catch {
            isWatched = !targetState
            statusBanner = "No se pudo sincronizar con Supabase."
        }
    }
}
