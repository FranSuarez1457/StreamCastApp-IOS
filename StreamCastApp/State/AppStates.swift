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

    /**
     * Inicializador privado para garantizar el patrón singleton en HomeState.
     */
    private init() {}

    /**
     * Carga en paralelo las secciones de la pantalla Inicio (tendencias, populares, aclamadas, continuar viendo y recomendaciones).
     *
     * @param force Si es true fuerza la recarga completa desde TMDB aunque ya existan datos cargados.
     */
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
            } else {
                self.becauseYouWatchedTitle = nil
                self.becauseYouWatchedItems = []
            }

            self.hasLoaded = true
        } catch {
            self.errorMessage = "No se pudo conectar con TMDB. Revisa tu conexión."
        }
        isLoading = false
    }

    /**
     * Actualiza únicamente la fila "Continuar viendo" fusionando progreso local y remoto de la cuenta activa.
     */
    func refreshContinueWatching() async {
        self.continueWatching = await MediaRepository.shared.getContinueWatchingMerged()
    }

    /**
     * Limpia los datos específicos de la cuenta en la pantalla de Inicio al cerrar sesión o cambiar de usuario.
     */
    func resetForAccountChange() {
        continueWatching = []
        becauseYouWatchedTitle = nil
        becauseYouWatchedItems = []
        hasLoaded = false
        errorMessage = nil
    }
}

struct ExploreCollection: Identifiable, Hashable {
    var id: String { title }
    let title: String
    let subtitle: String
    let tag: String
    let category: String
    let imageUrl: String
    var collectionIds: [Int] = []
    var companyIds: [Int] = []
    var customTvIds: [Int] = []
    var customMovieIds: [Int] = []
    var genreIds: String = ""
    var keywordIds: String = ""
    var withoutGenres: String = ""

    static let allCollections: [ExploreCollection] = [
        // Sagas
        ExploreCollection(
            title: "Hielo y Fuego", subtitle: "PONIENTE Y DRAGONES", tag: "SAGA", category: "Sagas",
            imageUrl: "https://image.tmdb.org/t/p/w780/zZqpAXxVSBtxV9qPBcscfXBcL2w.jpg",
            customTvIds: [1399, 94997, 224372, 325709], customMovieIds: [591278, 492606]
        ),
        ExploreCollection(
            title: "Dune", subtitle: "UNIVERSO ARRAKIS", tag: "SAGA", category: "Sagas",
            imageUrl: "https://image.tmdb.org/t/p/w780/qVgZu5BTx6pu4owCvVOm4zjTfOi.jpg",
            collectionIds: [726871], customTvIds: [90228, 19566, 9156], customMovieIds: [841, 191720]
        ),
        ExploreCollection(
            title: "Marvel", subtitle: "UNIVERSO CINEMATOGRÁFICO", tag: "SAGA", category: "Sagas",
            imageUrl: "https://image.tmdb.org/t/p/w780/7RyHsO4yDXtBv1zUU3mTpHeQ0d5.jpg",
            companyIds: [420],
            customTvIds: [118924, 114695, 84958, 85271, 88396, 88329, 92749, 91363, 138502, 202555, 138501, 122226, 114472, 92782, 92783, 61889, 38472, 62126, 62127, 62285, 67178, 1403, 61550],
            customMovieIds: [1771, 315635, 429617, 634649, 927833, 774752]
        ),
        ExploreCollection(
            title: "Star Wars", subtitle: "SAGA SKYWALKER Y GALAXIA", tag: "SAGA", category: "Sagas",
            imageUrl: "https://image.tmdb.org/t/p/w780/zqkmTXzjkAgXmEWLRsY4UpTWCeo.jpg",
            collectionIds: [10],
            customTvIds: [82856, 114461, 83867, 92830, 115036, 202879, 105971, 4194, 60554, 101978, 198109, 201285],
            customMovieIds: [330459, 348350, 12180, 76180]
        ),
        ExploreCollection(
            title: "Harry Potter", subtitle: "MUNDO MÁGICO", tag: "SAGA", category: "Sagas",
            imageUrl: "https://image.tmdb.org/t/p/w780/bfh9Z3Ghz4FOJAfLOAhmc3ccnHU.jpg",
            collectionIds: [1241, 435259], customTvIds: [224377], customMovieIds: [899082, 482408]
        ),
        ExploreCollection(
            title: "El Señor de los Anillos", subtitle: "TIERRA MEDIA", tag: "SAGA", category: "Sagas",
            imageUrl: "https://image.tmdb.org/t/p/w780/ctiw6FZK4N36LmkjSklWEbuvlq9.jpg",
            collectionIds: [119, 121938], customTvIds: [84773], customMovieIds: [839033, 123, 453779]
        ),
        ExploreCollection(
            title: "Jurassic Park", subtitle: "ERA DE DINOSAURIOS", tag: "SAGA", category: "Sagas",
            imageUrl: "https://image.tmdb.org/t/p/w780/4SyDTF02R5BepqSdQmOaNCHObzF.jpg",
            collectionIds: [328], customTvIds: [93741, 237512], customMovieIds: [150354]
        ),
        ExploreCollection(
            title: "Piratas del Caribe", subtitle: "AVENTURAS EN ALTA MAR", tag: "SAGA", category: "Sagas",
            imageUrl: "https://image.tmdb.org/t/p/w780/uRNgkJSkNBFbbn9fPsEjDIy8Sh3.jpg",
            collectionIds: [295]
        ),
        ExploreCollection(
            title: "Acción Non-Stop", subtitle: "WICK & IMPOSIBLE", tag: "SAGA", category: "Sagas",
            imageUrl: "https://image.tmdb.org/t/p/w780/7I6VUdPj6tQECNHdviJkUHD2u89.jpg",
            collectionIds: [404609, 87359], customTvIds: [72710]
        ),
        ExploreCollection(
            title: "James Bond 007", subtitle: "LICENCIA PARA MATAR", tag: "SAGA", category: "Sagas",
            imageUrl: "https://image.tmdb.org/t/p/w780/wkA622CCN2X0uwpgqYEOnUYEDf5.jpg",
            collectionIds: [645], customMovieIds: [863319, 135921]
        ),
        ExploreCollection(
            title: "Juegos del Hambre", subtitle: "DISTOPÍA & REBELIÓN", tag: "SAGA", category: "Sagas",
            imageUrl: "https://image.tmdb.org/t/p/w780/eVYChqJavS1DCXFeJE2lzVUMLKp.jpg",
            collectionIds: [131635], customMovieIds: [76479]
        ),
        ExploreCollection(
            title: "Fast & Furious", subtitle: "A TODO GAS", tag: "SAGA", category: "Sagas",
            imageUrl: "https://image.tmdb.org/t/p/w780/4XM8DUTQb3lhLemJC51Jx4a2EuA.jpg",
            collectionIds: [9485], customTvIds: [95594], customMovieIds: [384018]
        ),
        ExploreCollection(
            title: "Universo DC", subtitle: "SUPERHÉROES", tag: "SAGA", category: "Sagas",
            imageUrl: "https://image.tmdb.org/t/p/w780/cfT29Im5VDvjE0RpyKOSdCKZal7.jpg",
            collectionIds: [263], customTvIds: [87739, 110492, 229516]
        ),
        ExploreCollection(
            title: "Godzilla & Kong", subtitle: "MONSTERVERSE Y TITANES", tag: "SAGA", category: "Sagas",
            imageUrl: "https://image.tmdb.org/t/p/w780/gvLG3Fnznkxl4SmYfcK8gUuqxM8.jpg",
            collectionIds: [535313], customTvIds: [157202, 203857]
        ),
        // Crimen & Misterio
        ExploreCollection(
            title: "True Crime", subtitle: "CASOS REALES", tag: "CRIMEN", category: "Crimen & Misterio",
            imageUrl: "https://image.tmdb.org/t/p/w780/5vUux2vNUTqwCzb7tVcH18XnsF.jpg",
            genreIds: "80,99", keywordIds: "10714"
        ),
        ExploreCollection(
            title: "Thrillers Psicológicos", subtitle: "GIROS INESPERADOS", tag: "SUSPENSE", category: "Crimen & Misterio",
            imageUrl: "https://image.tmdb.org/t/p/w780/lavdyiJWciCJvyLG37ZOs6HJijg.jpg",
            genreIds: "53,9648"
        ),
        ExploreCollection(
            title: "Mafia & Crimen", subtitle: "EL PADRINO Y GÁNGSTERS", tag: "CLÁSICO", category: "Crimen & Misterio",
            imageUrl: "https://image.tmdb.org/t/p/w780/ejdD20cdHNFAYAN2DlqPToXKyzx.jpg",
            collectionIds: [230], keywordIds: "10085"
        ),
        ExploreCollection(
            title: "Zombis & Apocalipsis", subtitle: "FIN DEL MUNDO", tag: "TERROR", category: "Crimen & Misterio",
            imageUrl: "https://image.tmdb.org/t/p/w780/lY2DhbA7Hy44fAKddr06UrXWWaQ.jpg",
            keywordIds: "12377"
        ),
        // Géneros
        ExploreCollection(
            title: "Animación & Familia", subtitle: "CLÁSICOS Y PIXAR", tag: "ANIMACIÓN", category: "Géneros",
            imageUrl: "https://image.tmdb.org/t/p/w780/g7CHF8gTLGooTbP4GznIGwaqAGL.jpg",
            genreIds: "16,10751"
        ),
        ExploreCollection(
            title: "Anime & Manga", subtitle: "ANIMACIÓN JAPONESA", tag: "ANIME", category: "Géneros",
            imageUrl: "https://image.tmdb.org/t/p/w780/m4TUa2ciEWSlk37rOsjiSIvZDXE.jpg",
            genreIds: "16", keywordIds: "210024"
        ),
        ExploreCollection(
            title: "Comedia", subtitle: "RISAS ASEGURADAS", tag: "COMEDIA", category: "Géneros",
            imageUrl: "https://image.tmdb.org/t/p/w780/iuRVt8tFiXDPGgzavhuSa3QHRxD.jpg",
            genreIds: "35"
        ),
        ExploreCollection(
            title: "Romance & Pasión", subtitle: "HISTORIAS DE AMOR", tag: "ROMANCE", category: "Géneros",
            imageUrl: "https://image.tmdb.org/t/p/w780/sCzcYW9h55WcesOqA12cgEr9Exw.jpg",
            genreIds: "10749"
        ),
        ExploreCollection(
            title: "Ciencia Ficción", subtitle: "VIAJES EN EL ESPACIO", tag: "SCI-FI", category: "Géneros",
            imageUrl: "https://image.tmdb.org/t/p/w780/8sNiAPPYU14PUepFNeSNGUTiHW.jpg",
            genreIds: "878"
        ),
        ExploreCollection(
            title: "Documentales", subtitle: "DESCUBRIR EL MUNDO", tag: "DOCUMENTAL", category: "Géneros",
            imageUrl: "https://image.tmdb.org/t/p/w780/5rnvqnooLuFUUIzeYSfkCdiyXQa.jpg",
            genreIds: "99"
        ),
        // Festividades
        ExploreCollection(
            title: "Terror & Halloween", subtitle: "NOCHE DE MIEDO", tag: "FESTIVIDAD", category: "Festividades",
            imageUrl: "https://image.tmdb.org/t/p/w780/ecKQlAEG95k62SMGhvX83oEqANK.jpg",
            genreIds: "27"
        ),
        ExploreCollection(
            title: "Especiales Navidad", subtitle: "FESTIVIDADES", tag: "FESTIVIDAD", category: "Festividades",
            imageUrl: "https://image.tmdb.org/t/p/w780/ih2xVgeMS8R5WUetYE8Mr9hVTlB.jpg",
            keywordIds: "207317|9916|260365|193048|196450|255088|5570|272288", withoutGenres: "27"
        )
    ]
}

@MainActor
final class SearchState: ObservableObject {
    static let shared = SearchState()

    @Published var query: String = ""
    @Published var activeCollection: ExploreCollection? = nil
    @Published var selectedCategory: String = "Todos"
    @Published var selectedFilterType: String = "Todo"
    @Published var results: [MediaItem] = []
    @Published var currentPage: Int = 1
    @Published var isLoading: Bool = false
    @Published var isLastPage: Bool = false

    let categories = ["Todos", "Sagas", "Géneros", "Crimen & Misterio", "Festividades"]
    let collections = ExploreCollection.allCollections

    /**
     * Inicializador privado para garantizar el patrón singleton en SearchState.
     */
    private init() {}

    /**
     * Filtra los resultados de búsqueda actuales según el chip de tipo activo ("Todo", "Películas" o "Series").
     *
     * @return Arreglo de MediaItem que cumplen el filtro de tipo seleccionado.
     */
    var filteredResults: [MediaItem] {
        switch selectedFilterType {
        case "Películas": return results.filter { $0.isMovie }
        case "Series": return results.filter { $0.isSeries }
        default: return results
        }
    }

    /**
     * Ejecuta una búsqueda paginada en TMDB por texto libre o por la colección editorial activa.
     *
     * @param reset Si es true reinicia la paginación a la página 1 y limpia los resultados previos.
     */
    func performSearch(reset: Bool = true) async {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty && activeCollection == nil {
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
            if let col = activeCollection {
                fetched = try await TmdbClient.shared.fetchExploreCollection(collection: col, page: currentPage)
            } else {
                fetched = try await TmdbClient.shared.searchMulti(query: trimmed, page: currentPage)
            }
            if fetched.isEmpty {
                isLastPage = true
            } else {
                let existingIds = Set(results.map(\.uniqueIdentityKey))
                results.append(contentsOf: fetched.filter { !existingIds.contains($0.uniqueIdentityKey) })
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
    /**
     * Devuelve el catálogo de opciones de género en español disponibles según si el contenedor muestra películas o series.
     *
     * @return Arreglo de nombres de género incluyendo "Todos los géneros" al inicio.
     */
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

    /**
     * Crea un contenedor de estado de catálogo para un tipo concreto de contenido.
     *
     * @param type Tipo de catálogo TMDB ("movie" para películas o "tv" para series).
     */
    private init(type: String) {
        self.type = type
    }

    /**
     * Carga una página del catálogo general aplicando los filtros activos de orden, género, plataforma y festividad.
     *
     * @param reset Si es true reinicia el listado desde la página 1.
     */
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

    /**
     * Inicializador privado para garantizar el patrón singleton en ProfileState.
     */
    private init() {}

    /**
     * Carga en paralelo desde Supabase los favoritos, títulos vistos, listas personalizadas y la clave Real-Debrid del usuario.
     */
    func loadAll() async {
        guard SupabaseClient.shared.userId != nil else {
            resetForAccountChange()
            return
        }
        isLoading = true
        async let favsTask: [MediaItem]? = try? SupabaseClient.shared.getFavorites()
        async let watchedTask: [MediaItem]? = try? SupabaseClient.shared.getWatched()
        async let listsTask: [UserListRecord]? = try? SupabaseClient.shared.getUserLists()
        await SupabaseClient.shared.refreshUserProfile()

        let (f, w, l) = await (favsTask, watchedTask, listsTask)
        if let f { self.savedList = f }
        if let w { self.watchedList = w }
        if let l { self.userLists = l }
        isLoading = false
    }

    /**
     * Limpia las colecciones en memoria del perfil al cerrar sesión o cambiar de cuenta.
     */
    func resetForAccountChange() {
        savedList = []
        watchedList = []
        userLists = []
        isLoading = false
    }
}
