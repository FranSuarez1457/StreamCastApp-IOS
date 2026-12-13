import Foundation

@MainActor
final class HomeState: ObservableObject {
    static let shared = HomeState()

    @Published var trendingBanner: [MediaItem] = []
    @Published var popularMovies: [MediaItem] = []
    @Published var popularSeries: [MediaItem] = []
    @Published var topRatedMovies: [MediaItem] = []
    @Published var continueWatching: [LocalMediaEntity] = []
    @Published var becauseYouWatchedTitle: String? = nil
    @Published var becauseYouWatchedItems: [MediaItem] = []
    @Published var hasLoaded = false
    @Published var isLoading = false
    @Published var errorMessage: String? = nil

    private init() {}

    func loadIfNeeded(force: Bool = false) async {
        if hasLoaded && !force {
            await refreshContinueWatching()
            return
        }
        isLoading = true
        errorMessage = nil

        do {
            async let trendingTask = TmdbClient.shared.getTrending()
            async let moviesTask = TmdbClient.shared.getPopularMovies(page: 1)
            async let seriesTask = TmdbClient.shared.getPopularSeries(page: 1)
            async let topRatedTask = TmdbClient.shared.getTopRatedMovies(page: 1)
            async let cwTask = MediaRepository.shared.getContinueWatchingMerged()
            async let watchedTask = try? SupabaseClient.shared.getWatched()

            let (trending, movies, series, topRated, cw, watched) = try await (
                trendingTask, moviesTask, seriesTask, topRatedTask, cwTask, watchedTask
            )

            self.trendingBanner = Array(trending.prefix(8))
            self.popularMovies = movies
            self.popularSeries = series
            self.topRatedMovies = topRated
            self.continueWatching = cw

            if let lastWatched = watched?.first, let tid = lastWatched.tmdbId {
                self.becauseYouWatchedTitle = "Porque viste \(lastWatched.title)"
                self.becauseYouWatchedItems = (try? await TmdbClient.shared.getRecommendations(tmdbId: tid, isSeries: lastWatched.isSeries)) ?? []
            }

            self.hasLoaded = true
        } catch {
            self.errorMessage = "No se pudo conectar con TMDB. Revisa tu conexión."
        }
        isLoading = false
    }

    func refreshContinueWatching() async {
        self.continueWatching = await MediaRepository.shared.getContinueWatchingMerged()
    }
}

@MainActor
final class SearchState: ObservableObject {
    static let shared = SearchState()

    @Published var query: String = ""
    @Published var activeCollectionTitle: String? = nil
    @Published var selectedCategory: String = "Todos"
    @Published var selectedFilterType: String = "Todo"
    @Published var results: [MediaItem] = []
    @Published var currentPage: Int = 1
    @Published var isLoading: Bool = false
    @Published var isLastPage: Bool = false

    let categories = ["Todos", "Sagas", "Géneros", "Crimen & Misterio", "Festividades"]
    let collections: [(title: String, category: String, subtitle: String)] = [
        ("Universo Marvel", "Sagas", "Superhéroes y multiverso"),
        ("Star Wars", "Sagas", "Ciencia ficción galáctica"),
        ("Terror y Suspense", "Géneros", "Miedo y tensión"),
        ("Animación y Pixar", "Géneros", "Para toda la familia"),
        ("Anime", "Géneros", "Series japonesas"),
        ("Crimen y Mafia", "Crimen & Misterio", "Thrillers policiales"),
        ("Navidad", "Festividades", "Especiales navideños"),
        ("Halloween", "Festividades", "Noche de brujas")
    ]

    private init() {}

    var filteredResults: [MediaItem] {
        switch selectedFilterType {
        case "Películas": return results.filter { $0.isMovie }
        case "Series": return results.filter { $0.isSeries }
        default: return results
        }
    }

    func performSearch(reset: Bool = true) async {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty && activeCollectionTitle == nil {
            results = []
            return
        }
        if reset {
            currentPage = 1
            isLastPage = false
            results = []
        }
        guard !isLoading && !isLastPage else { return }
        isLoading = true
        do {
            let fetched: [MediaItem]
            if let col = activeCollectionTitle {
                fetched = try await TmdbClient.shared.fetchExploreCollection(title: col, page: currentPage)
            } else {
                fetched = try await TmdbClient.shared.searchMulti(query: trimmed, page: currentPage)
            }
            if fetched.isEmpty {
                isLastPage = true
            } else {
                let existingIds = Set(results.map(\.id))
                results.append(contentsOf: fetched.filter { !existingIds.contains($0.id) })
                currentPage += 1
            }
        } catch {
            // Ignoramos silenciosamente si falla una página
        }
        isLoading = false
    }
}

@MainActor
final class CatalogStateHolder: ObservableObject {
    let type: String // "movie" o "tv"
    var isMovie: Bool { type == "movie" }

    let sortOptions = ["Populares", "Mejor valoradas", "Más recientes", "A - Z"]
    var genreOptions: [String] {
        if isMovie {
            return ["Todos los géneros", "Acción", "Aventura", "Animación", "Ciencia Ficción", "Comedia", "Crimen", "Documental", "Drama", "Familia", "Fantasía", "Misterio", "Romance", "Terror", "Suspense", "Bélica", "Western"]
        } else {
            return ["Todos los géneros", "Acción y Aventura", "Animación", "Ciencia Ficción y Fantasía", "Comedia", "Crimen", "Documental", "Drama", "Familia", "Misterio", "Telenovela", "Western"]
        }
    }
    let platformOptions = ["Todas", "Netflix", "Max (HBO)", "Disney+", "Prime Video", "Apple TV+", "SkyShowtime", "Movistar+", "Filmin"]
    let holidayOptions = ["Todas", "Navidad", "Halloween", "San Valentín", "Verano"]

    @Published var selectedSort = "Populares"
    @Published var selectedGenre = "Todos los géneros"
    @Published var selectedPlatform = "Todas"
    @Published var selectedHoliday = "Todas"
    @Published var mediaList: [MediaItem] = []
    @Published var currentPage = 1
    @Published var isLoading = false
    @Published var isLastPage = false
    @Published var errorMessage: String? = nil

    static let movies = CatalogStateHolder(type: "movie")
    static let series = CatalogStateHolder(type: "tv")

    private init(type: String) {
        self.type = type
    }

    func load(reset: Bool = false) async {
        if reset {
            currentPage = 1
            isLastPage = false
            mediaList = []
        }
        guard !isLoading && !isLastPage else { return }
        isLoading = true
        errorMessage = nil
        do {
            let items = try await TmdbClient.shared.getGeneralCatalog(
                type: type,
                page: currentPage,
                sort: selectedSort,
                genreName: selectedGenre,
                platformName: selectedPlatform,
                holidayName: selectedHoliday
            )
            if items.isEmpty {
                isLastPage = true
            } else {
                let ids = Set(mediaList.map(\.id))
                mediaList.append(contentsOf: items.filter { !ids.contains($0.id) })
                currentPage += 1
            }
        } catch {
            if mediaList.isEmpty {
                errorMessage = "Error cargando el catálogo."
            }
        }
        isLoading = false
    }
}

@MainActor
final class ProfileState: ObservableObject {
    static let shared = ProfileState()

    @Published var savedList: [MediaItem] = []
    @Published var watchedList: [MediaItem] = []
    @Published var userLists: [UserListRecord] = []
    @Published var isLoading = false

    private init() {}

    func loadAll() async {
        isLoading = true
        async let favs = try? SupabaseClient.shared.getFavorites()
        async let watched = try? SupabaseClient.shared.getWatched()
        async let lists = try? SupabaseClient.shared.getUserLists()
        _ = try? await SupabaseClient.shared.fetchRealDebridKey()

        let (f, w, l) = await (favs, watched, lists)
        self.savedList = f ?? []
        self.watchedList = w ?? []
        self.userLists = l ?? []
        isLoading = false
    }
}
