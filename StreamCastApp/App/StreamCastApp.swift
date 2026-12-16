import SwiftUI

@main
struct StreamCastApp: App {
    @StateObject private var supabase = SupabaseClient.shared
    @StateObject private var router = AppRouter()
    @StateObject private var network = NetworkMonitor.shared

    var body: some Scene {
        WindowGroup {
            Group {
                if supabase.isLoggedIn {
                    MainTabContainerView()
                        .environmentObject(router)
                        .environmentObject(supabase)
                        .environmentObject(network)
                } else {
                    LoginView()
                        .environmentObject(supabase)
                }
            }
            .preferredColorScheme(.dark)
            .tint(.primaryAccentBright)
        }
    }
}

struct MainTabContainerView: View {
    @EnvironmentObject var router: AppRouter
    @EnvironmentObject var supabase: SupabaseClient

    var body: some View {
        NavigationStack(path: $router.path) {
            TabView(selection: $router.selectedTab) {
                HomeView()
                    .tabItem { Label(MainTab.home.rawValue, systemImage: MainTab.home.iconName) }
                    .tag(MainTab.home)

                SearchView()
                    .tabItem { Label(MainTab.search.rawValue, systemImage: MainTab.search.iconName) }
                    .tag(MainTab.search)

                CatalogView(state: CatalogStateHolder.movies)
                    .tabItem { Label(MainTab.movies.rawValue, systemImage: MainTab.movies.iconName) }
                    .tag(MainTab.movies)

                CatalogView(state: CatalogStateHolder.series)
                    .tabItem { Label(MainTab.series.rawValue, systemImage: MainTab.series.iconName) }
                    .tag(MainTab.series)

                ProfileView()
                    .tabItem { Label(MainTab.profile.rawValue, systemImage: MainTab.profile.iconName) }
                    .tag(MainTab.profile)
            }
            .toolbarBackground(Color.bottomNavBackground, for: .tabBar)
            .toolbarBackground(.visible, for: .tabBar)
            .navigationDestination(for: AppRoute.self) { route in
                switch route {
                case .mediaDetail(let item):
                    MediaDetailView(item: item)
                case .episodeDetail(let seriesName, let seriesTmdbId, let posterUrl, let episode):
                    EpisodeDetailView(
                        seriesName: seriesName,
                        seriesTmdbId: seriesTmdbId,
                        posterUrl: posterUrl,
                        episode: episode
                    )
                case .platformCatalog(let platform):
                    PlatformCatalogView(platform: platform)
                case .watchedList:
                    WatchedListView()
                case .downloads:
                    DownloadsView()
                }
            }
        }
        .fullScreenCover(item: $router.activePlayerPayload) { payload in
            PlayerView(payload: payload)
        }
        .task(id: supabase.userId) {
            await supabase.refreshUserProfile()
        }
        .onChange(of: supabase.userId) { _ in
            router.popToRoot()
            HomeState.shared.resetForAccountChange()
            ProfileState.shared.resetForAccountChange()
        }
    }
}
