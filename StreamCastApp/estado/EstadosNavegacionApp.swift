import SwiftUI

/// Pestañas principales de la barra inferior de la aplicación.
enum PestanaPrincipal: String, CaseIterable, Hashable {
    case inicio = "Inicio"
    case buscar = "Buscar"
    case peliculas = "Películas"
    case series = "Series"
    case perfil = "Perfil"

    /**
     * Devuelve el nombre del símbolo SF Symbol asociado a cada pestaña principal de la aplicación.
     *
     * @return Nombre del icono SF Symbol correspondiente a la pestaña.
     */
    var nombreIcono: String {
        switch self {
        case .inicio: return "house.fill"
        case .buscar: return "magnifyingglass"
        case .peliculas: return "film.fill"
        case .series: return "tv.fill"
        case .perfil: return "person.crop.circle.fill"
        }
    }
}

/// Rutas de navegación soportadas dentro de la pila principal de la aplicación.
enum RutaApp: Hashable {
    case detalleMultimedia(ElementoMultimedia)
    case detalleEpisodio(
        nombreSerie: String,
        idTmdbSerie: String,
        urlPoster: String?,
        episodio: Episodio
    )
    case catalogoPlataforma(plataforma: Plataforma)
    case listaVistos
    case descargas
}

/// Paquete de metadatos necesarios para lanzar el reproductor de vídeo a pantalla completa.
struct DatosReproduccion: Identifiable, Hashable {
    let id = UUID()
    let urlVideo: String
    let titulo: String
    let urlsAlternativas: [String]
    let urlPoster: String?
    let idMedio: String
    let tipoMedio: String
    let posicionInicialMs: Int64
    let idImdbSerie: String?
    let idTmdbSerie: Int?
    let numeroTemporada: Int?
    let numeroEpisodio: Int?
    let tituloSerie: String?
}

/// Enrutador observable que gestiona la pestaña activa, la pila de navegación y la apertura del reproductor.
@MainActor
final class EnrutadorApp: ObservableObject {
    @Published var pestanaSeleccionada: PestanaPrincipal = .inicio
    @Published var ruta = NavigationPath()
    @Published var datosReproductorActivo: DatosReproduccion? = nil

    /**
     * Añade una nueva ruta al historial de navegación para mostrar la pantalla destino.
     *
     * @param destino Ruta de navegación definida en RutaApp.
     */
    func navegar(a destino: RutaApp) {
        ruta.append(destino)
    }

    /**
     * Reinicia la pila de navegación volviendo a la vista raíz de la pestaña actual.
     */
    func volverARaiz() {
        ruta = NavigationPath()
    }

    /**
     * Lanza el reproductor de vídeo a pantalla completa con la configuración del contenido indicado.
     *
     * @param datos Estructura DatosReproduccion con la URL principal, alternativas, minuto de inicio y metadatos.
     */
    func abrirReproductor(_ datos: DatosReproduccion) {
        datosReproductorActivo = datos
    }
}
