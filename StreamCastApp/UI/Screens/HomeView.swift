import SwiftUI

struct HomeView: View {
    @EnvironmentObject var router: AppRouter
    @EnvironmentObject var supabase: SupabaseClient
    @EnvironmentObject var network: NetworkMonitor
    @Environment(\.scenePhase) private var scenePhase
    @ObservedObject private var state = HomeState.shared

    var body: some View {
        Group {
            if let error = state.errorMessage, !state.hasLoaded {
                OfflineStateView(message: error) {
                    Task { await state.loadIfNeeded(force: true) }
                }
            } else if state.isLoading && !state.hasLoaded {
                ProgressView("Cargando StreamCast...")
                    .tint(.primaryAccentBright)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.darkBackground)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 24) {
                        HeroBannerView(items: state.trendingBanner) { item in
                            router.navigate(to: .mediaDetail(item))
                        }

                        ContinueWatchingRow(
                            items: state.continueWatching,
                            onResume: { entity in
                                let normalizedType = MediaItem.normalizeMediaType(entity.type)
                                let isSeries = normalizedType == "serie"
                                let extractedTmdbId = MediaItem.extractTmdbId(from: entity.mediaId)
                                let resumePositionMs = entity.currentPositionMs > 0
                                    ? entity.currentPositionMs
                                    : Int64(entity.currentMinute) * 60_000
                                if let videoUrl = entity.videoUrl, !videoUrl.isEmpty {
                                    router.launchPlayer(
                                        PlayerLaunchPayload(
                                            videoUrl: videoUrl,
                                            title: entity.title ?? "Reproduciendo",
                                            alternativeUrls: [],
                                            posterUrl: entity.posterUrl,
                                            mediaId: entity.mediaId,
                                            mediaType: normalizedType,
                                            startPositionMs: resumePositionMs,
                                            seriesImdbId: nil,
                                            seriesTmdbId: extractedTmdbId,
                                            seasonNumber: entity.season,
                                            episodeNumber: entity.episode,
                                            seriesTitle: isSeries ? entity.title : nil
                                        )
                                    )
                                } else {
                                    router.navigate(to: .mediaDetail(
                                        MediaItem(
                                            id: entity.mediaId,
                                            title: entity.title ?? "",
                                            type: normalizedType,
                                            posterUrl: entity.posterUrl,
                                            link: entity.mediaId
                                        )
                                    ))
                                }
                            },
                            onRemove: { entity in
                                Task {
                                    await MediaRepository.shared.removeFromContinueWatching(mediaId: entity.mediaId)
                                    await state.refreshContinueWatching()
                                }
                            }
                        )

                        if let title = state.becauseYouWatchedTitle, !state.becauseYouWatchedItems.isEmpty {
                            MediaHorizontalRow(title: title, items: state.becauseYouWatchedItems) { item in
                                router.navigate(to: .mediaDetail(item))
                            }
                        }

                        MediaHorizontalRow(title: "Películas Populares", items: state.popularMovies) { item in
                            router.navigate(to: .mediaDetail(item))
                        }

                        MediaHorizontalRow(title: "Series Populares", items: state.popularSeries) { item in
                            router.navigate(to: .mediaDetail(item))
                        }

                        MediaHorizontalRow(title: "Joyas Aclamadas", items: state.topRatedMovies) { item in
                            router.navigate(to: .mediaDetail(item))
                        }
                    }
                    .padding(.bottom, 28)
                }
                .background(Color.darkBackground)
                .refreshable {
                    await state.loadIfNeeded(force: true)
                }
            }
        }
        .overlay(alignment: .topTrailing) {
            if UIDevice.current.userInterfaceIdiom == .pad {
                CastDeviceButton()
                    .padding(6)
                    .background(Color.black.opacity(0.6))
                    .clipShape(Circle())
                    .overlay(Circle().stroke(Color.white.opacity(0.15), lineWidth: 1))
                    .padding(.top, 14)
                    .padding(.trailing, 18)
            }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                HStack(spacing: 8) {
                    Image("app_logo")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 28, height: 28)
                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    Text("StreamCast")
                        .font(.headline.bold())
                        .foregroundStyle(Color.textPrimary)
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                CastDeviceButton()
            }
        }
        .task(id: supabase.userId) {
            await state.loadIfNeeded(force: !state.hasLoaded)
        }
        .onAppear {
            if state.hasLoaded {
                Task { await state.refreshContinueWatching() }
            }
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active && state.hasLoaded {
                Task { await state.refreshContinueWatching() }
            }
        }
        .onReceive(network.networkRestored) { _ in
            if !state.hasLoaded {
                Task { await state.loadIfNeeded(force: true) }
            }
        }
    }
}
