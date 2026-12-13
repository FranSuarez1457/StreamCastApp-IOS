import SwiftUI

struct HomeView: View {
    @EnvironmentObject var router: AppRouter
    @EnvironmentObject var network: NetworkMonitor
    @StateObject private var state = HomeState.shared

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
                                if let videoUrl = entity.videoUrl, !videoUrl.isEmpty {
                                    router.launchPlayer(
                                        PlayerLaunchPayload(
                                            videoUrl: videoUrl,
                                            title: entity.title ?? "Reproduciendo",
                                            alternativeUrls: [],
                                            posterUrl: entity.posterUrl,
                                            mediaId: entity.mediaId,
                                            mediaType: entity.type ?? "movie",
                                            startPositionMs: entity.currentPositionMs,
                                            seriesImdbId: nil,
                                            seriesTmdbId: Int(entity.mediaId),
                                            seasonNumber: nil,
                                            episodeNumber: nil,
                                            seriesTitle: nil
                                        )
                                    )
                                } else {
                                    router.navigate(to: .mediaDetail(
                                        MediaItem(
                                            id: entity.mediaId,
                                            title: entity.title ?? "",
                                            type: entity.type ?? "movie",
                                            posterUrl: entity.posterUrl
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
        .navigationTitle("Inicio")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                AirPlayButton()
                    .frame(width: 28, height: 28)
            }
        }
        .task {
            await state.loadIfNeeded()
        }
        .onReceive(network.networkRestored) { _ in
            if !state.hasLoaded {
                Task { await state.loadIfNeeded(force: true) }
            }
        }
    }
}
