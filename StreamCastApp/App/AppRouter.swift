import SwiftUI

enum MainTab: String, CaseIterable, Hashable {
    case home = "Inicio"
    case search = "Buscar"
    case movies = "Películas"
    case series = "Series"
    case profile = "Perfil"

    /**
     * Devuelve el nombre del símbolo SF Symbol asociado a cada pestaña principal de la aplicación.
     *
     * @return Nombre del icono SF Symbol correspondiente a la pestaña.
     */
    var iconName: String {
        switch self {
        case .home: return "house.fill"
        case .search: return "magnifyingglass"
        case .movies: return "film.fill"
        case .series: return "tv.fill"
        case .profile: return "person.crop.circle.fill"
        }
    }
}

enum AppRoute: Hashable {
    case mediaDetail(MediaItem)
    case episodeDetail(
        seriesName: String,
        seriesTmdbId: String,
        posterUrl: String?,
        episode: Episode
    )
    case platformCatalog(platform: Platform)
    case watchedList
    case downloads
}

struct PlayerLaunchPayload: Identifiable, Hashable {
    let id = UUID()
    let videoUrl: String
    let title: String
    let alternativeUrls: [String]
    let posterUrl: String?
    let mediaId: String
    let mediaType: String
    let startPositionMs: Int64
    let seriesImdbId: String?
    let seriesTmdbId: Int?
    let seasonNumber: Int?
    let episodeNumber: Int?
    let seriesTitle: String?
}

@MainActor
final class AppRouter: ObservableObject {
    @Published var selectedTab: MainTab = .home
    @Published var path = NavigationPath()
    @Published var activePlayerPayload: PlayerLaunchPayload? = nil

    /**
     * Añade una nueva ruta al historial de navegación para mostrar la pantalla destino.
     *
     * @param route Ruta de navegación definida en AppRoute (detalle, episodio, catálogo, vistos o descargas).
     */
    func navigate(to route: AppRoute) {
        path.append(route)
    }

    /**
     * Reinicia la pila de navegación volviendo a la vista raíz de la pestaña actual.
     */
    func popToRoot() {
        path = NavigationPath()
    }

    /**
     * Lanza el reproductor de vídeo a pantalla completa con la configuración del medio indicado.
     *
     * @param payload Estructura PlayerLaunchPayload con la URL principal, alternativas, posición inicial y metadatos.
     */
    func launchPlayer(_ payload: PlayerLaunchPayload) {
        activePlayerPayload = payload
    }
}
