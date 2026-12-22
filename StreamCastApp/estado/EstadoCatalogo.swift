import Foundation

/// Contenedor de estado reutilizable para los catálogos paginados de Películas y Series con ReglasBusquedaCatalogo.
@MainActor
final class EstadoCatalogo: ObservableObject {
    let tipo: String // "movie" o "tv"

    /**
     * Indica si este catálogo corresponde a películas ("movie") o a series ("tv").
     *
     * @return true si es catálogo de películas; false si es de series.
     */
    var esPelicula: Bool { tipo == "movie" }

    let opcionesOrden = ReglasBusquedaCatalogo.opcionesOrden

    /**
     * Devuelve el catálogo de opciones de género en español aplicando ReglasBusquedaCatalogo.
     *
     * @return Arreglo de nombres de género incluyendo "Todos los géneros" al inicio.
     */
    var opcionesGenero: [String] {
        ReglasBusquedaCatalogo.opcionesGenero(esPelicula: esPelicula)
    }

    let opcionesPlataforma = ReglasBusquedaCatalogo.opcionesPlataforma
    let opcionesFestividad = ReglasBusquedaCatalogo.opcionesFestividad

    @Published var ordenSeleccionado = "Populares"
    @Published var generoSeleccionado = "Todos los géneros"
    @Published var plataformaSeleccionada = "Todas"
    @Published var festividadSeleccionada = "Todas"
    @Published var listaMultimedia: [ElementoMedia] = []
    @Published var paginaActual = 1
    @Published var estaCargando = false
    @Published var esUltimaPagina = false
    @Published var mensajeError: String? = nil

    static let peliculas = EstadoCatalogo(tipo: "movie")
    static let series = EstadoCatalogo(tipo: "tv")

    /**
     * Crea un contenedor de estado de catálogo para un tipo concreto de contenido.
     *
     * @param tipo Tipo de catálogo TMDB ("movie" para películas o "tv" para series).
     */
    private init(tipo: String) {
        self.tipo = tipo
    }

    /**
     * Carga una página del catálogo general mediante el caso de uso ObtenerCatalogoGeneral.
     *
     * @param reiniciar Si es true reinicia el listado desde la página 1.
     */
    func cargar(reiniciar: Bool = false) async {
        if reiniciar {
            paginaActual = 1
            esUltimaPagina = false
            listaMultimedia = []
        }
        guard !estaCargando && !esUltimaPagina else { return }
        estaCargando = true
        mensajeError = nil
        do {
            let elementos = try await ContenedorDependencias.compartido.obtenerCatalogoGeneral.ejecutar(
                tipo: tipo,
                pagina: paginaActual,
                orden: ordenSeleccionado,
                nombreGenero: generoSeleccionado,
                nombrePlataforma: plataformaSeleccionada,
                nombreFestividad: festividadSeleccionada
            )
            if elementos.isEmpty {
                esUltimaPagina = true
            } else {
                let claves = Set(listaMultimedia.map(\.claveIdentidadUnica))
                listaMultimedia.append(contentsOf: elementos.filter { !claves.contains($0.claveIdentidadUnica) })
                paginaActual += 1
            }
        } catch {
            if listaMultimedia.isEmpty {
                mensajeError = GestorIdioma.compartido.texto("Error cargando el catálogo.")
            }
        }
        estaCargando = false
    }
}
