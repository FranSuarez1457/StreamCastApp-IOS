import Foundation

/// Contrato sustituible para el repositorio de catálogo, permitiendo inyectar implementaciones simuladas en pruebas unitarias.
protocol ProtocoloRepositorioCatalogo {
    /**
     * Realiza una búsqueda múltiple de películas y series en el catálogo remoto.
     * @param consulta Texto libre de búsqueda.
     * @param pagina Número de página solicitada.
     * @return Lista de elementos multimedia encontrados.
     */
    func buscarMulti(consulta: String, pagina: Int) async throws -> [ElementoMedia]

    /**
     * Obtiene el catálogo general filtrado por tipo, orden, género, plataforma o festividad.
     * @param tipo Tipo de contenido ("movie" o "tv").
     * @param pagina Número de página solicitada.
     * @param orden Criterio de ordenación de TMDB.
     * @param nombreGenero Nombre del género a filtrar o "Todos".
     * @param nombrePlataforma Nombre de la plataforma a filtrar o "Todos".
     * @param nombreFestividad Nombre de la festividad a filtrar o "Ninguna".
     * @return Lista de elementos multimedia del catálogo filtrado.
     */
    func obtenerCatalogoGeneral(tipo: String, pagina: Int, orden: String, nombreGenero: String, nombrePlataforma: String, nombreFestividad: String) async throws -> [ElementoMedia]
}

/// Alias de compatibilidad hacia RepositorioCatalogo.
typealias ClienteTmdb = RepositorioCatalogo

/// Repositorio que coordina las fuentes TMDB de catálogo, búsqueda y detalles de películas y series.
final class RepositorioCatalogo: ProtocoloRepositorioCatalogo {
    static let compartido = RepositorioCatalogo()

    private let http = EjecutorHttpTmdb()
    private lazy var fuenteCatalogo = FuenteDatosCatalogoTmdb(http: http)
    private lazy var fuenteBusqueda = FuenteDatosBusquedaTmdb(http: http)
    private lazy var fuenteDetalles = FuenteDatosDetallesTmdb(http: http)

    /**
     * Inicializador para uso por inyección o singleton compartido.
     */
    init() {}

    /**
     * Obtiene las tendencias semanales globales (películas y series).
     *
     * @return Arreglo de ElementoMedia en tendencia.
     * @throws Error si falla la consulta a TMDB.
     */
    func obtenerTendencias() async throws -> [ElementoMedia] {
        try await fuenteCatalogo.obtenerTendencias()
    }

    /**
     * Obtiene una página de películas populares.
     *
     * @param pagina Número de página a consultar.
     * @return Arreglo de ElementoMedia de tipo película.
     * @throws Error si falla la consulta.
     */
    func obtenerPeliculasPopulares(pagina: Int = 1) async throws -> [ElementoMedia] {
        try await fuenteCatalogo.obtenerPeliculasPopulares(pagina: pagina)
    }

    /**
     * Obtiene una página de series populares.
     *
     * @param pagina Número de página a consultar.
     * @return Arreglo de ElementoMedia de tipo serie.
     * @throws Error si falla la consulta.
     */
    func obtenerSeriesPopulares(pagina: Int = 1) async throws -> [ElementoMedia] {
        try await fuenteCatalogo.obtenerSeriesPopulares(pagina: pagina)
    }

    /**
     * Obtiene una página de películas mejor valoradas.
     *
     * @param pagina Número de página a consultar.
     * @return Arreglo de ElementoMedia mejor valorados.
     * @throws Error si falla la consulta.
     */
    func obtenerPeliculasMejorValoradas(pagina: Int = 1) async throws -> [ElementoMedia] {
        try await fuenteCatalogo.obtenerPeliculasMejorValoradas(pagina: pagina)
    }

    /**
     * Obtiene recomendaciones personalizadas para un título dado.
     *
     * @param idTmdb Identificador TMDB de referencia.
     * @param esSerie Indica si es serie o película.
     * @return Arreglo de ElementoMedia recomendados.
     * @throws Error si falla la consulta.
     */
    func obtenerRecomendaciones(idTmdb: Int, esSerie: Bool) async throws -> [ElementoMedia] {
        try await fuenteDetalles.obtenerRecomendaciones(idTmdb: idTmdb, esSerie: esSerie)
    }

    /**
     * Obtiene títulos similares a una película o serie concreta.
     *
     * @param idTmdb Identificador TMDB de referencia.
     * @param esSerie Indica si es serie o película.
     * @return Arreglo de ElementoMedia similares.
     * @throws Error si falla la consulta.
     */
    func obtenerSimilares(idTmdb: Int, esSerie: Bool) async throws -> [ElementoMedia] {
        try await fuenteDetalles.obtenerSimilares(idTmdb: idTmdb, esSerie: esSerie)
    }

    /**
     * Realiza una búsqueda multi-entidad por texto libre.
     *
     * @param consulta Texto a buscar.
     * @param pagina Página de resultados.
     * @return Arreglo de ElementoMedia coincidentes.
     * @throws Error si falla la consulta.
     */
    func buscarMulti(consulta: String, pagina: Int = 1) async throws -> [ElementoMedia] {
        try await fuenteBusqueda.buscarMulti(consulta: consulta, pagina: pagina)
    }

    /**
     * Resuelve un título por nombre y tipo en TMDB cuando falta su ID numérico.
     *
     * @param titulo Título del contenido.
     * @param esSerie Indica si es serie o película.
     * @return ElementoMedia encontrado o nil.
     */
    func resolverElementoPorTitulo(titulo: String, esSerie: Bool) async -> ElementoMedia? {
        await fuenteBusqueda.resolverElementoPorTitulo(titulo: titulo, esSerie: esSerie)
    }

    /**
     * Obtiene el catálogo general filtrado por orden, género, plataforma y festividad.
     *
     * @param tipo Tipo ("movie" o "tv").
     * @param pagina Página a consultar.
     * @param orden Criterio de ordenación.
     * @param nombreGenero Género seleccionado.
     * @param nombrePlataforma Plataforma OTT seleccionada.
     * @param nombreFestividad Festividad seleccionada.
     * @return Arreglo de ElementoMedia filtrados.
     * @throws Error si falla la consulta.
     */
    func obtenerCatalogoGeneral(tipo: String, pagina: Int, orden: String, nombreGenero: String, nombrePlataforma: String, nombreFestividad: String) async throws -> [ElementoMedia] {
        try await fuenteCatalogo.obtenerCatalogoGeneral(tipo: tipo, pagina: pagina, orden: orden, nombreGenero: nombreGenero, nombrePlataforma: nombrePlataforma, nombreFestividad: nombreFestividad)
    }

    /**
     * Obtiene el catálogo filtrado para una plataforma de streaming en España.
     *
     * @param idProveedor Identificador de proveedor TMDB.
     * @param filtroTipo Filtro de tipo ("Todo", "Películas" o "Series").
     * @param nombreGenero Género seleccionado.
     * @param pagina Página a consultar.
     * @return Arreglo de ElementoMedia de la plataforma.
     * @throws Error si falla la consulta.
     */
    func obtenerCatalogoFiltrado(idProveedor: Int, filtroTipo: String, nombreGenero: String, pagina: Int) async throws -> [ElementoMedia] {
        try await fuenteCatalogo.obtenerCatalogoFiltrado(idProveedor: idProveedor, filtroTipo: filtroTipo, nombreGenero: nombreGenero, pagina: pagina)
    }

    /**
     * Obtiene todos los títulos de una colección editorial deduplicados.
     *
     * @param coleccion Definición ColeccionExplorar.
     * @param pagina Número de página.
     * @return Arreglo de ElementoMedia pertenecientes a la colección.
     * @throws Error si falla la consulta.
     */
    func obtenerColeccionExplorar(coleccion: ColeccionExplorar, pagina: Int = 1) async throws -> [ElementoMedia] {
        try await fuenteCatalogo.obtenerColeccionExplorar(coleccion: coleccion, pagina: pagina)
    }

    /**
     * Obtiene la ficha completa de una película desde TMDB.
     *
     * @param idTmdb Identificador TMDB de la película.
     * @return Estructura DetallesPelicula.
     * @throws Error si falla la consulta.
     */
    func obtenerDetallesPelicula(idTmdb: Int) async throws -> DetallesPelicula {
        try await fuenteDetalles.obtenerDetallesPelicula(idTmdb: idTmdb)
    }

    /**
     * Obtiene la ficha completa de una serie desde TMDB.
     *
     * @param idTmdb Identificador TMDB de la serie.
     * @return Estructura DetallesSerie.
     * @throws Error si falla la consulta.
     */
    func obtenerDetallesSerie(idTmdb: Int) async throws -> DetallesSerie {
        try await fuenteDetalles.obtenerDetallesSerie(idTmdb: idTmdb)
    }

    func obtenerEstadoTemporadasSerie(idTmdb: Int) async -> (temporadas: [(numero: Int, totalEpisodios: Int)], valoracion: String)? {
        await fuenteDetalles.obtenerEstadoTemporadasSerie(idTmdb: idTmdb)
    }

    /**
     * Obtiene los episodios de una temporada concreta de una serie.
     *
     * @param idTmdb Identificador TMDB de la serie.
     * @param numeroTemporada Número de temporada.
     * @return Arreglo de Episodio.
     * @throws Error si falla la consulta.
     */
    func obtenerEpisodiosTemporada(idTmdb: Int, numeroTemporada: Int) async throws -> [Episodio] {
        try await fuenteDetalles.obtenerEpisodiosTemporada(idTmdb: idTmdb, numeroTemporada: numeroTemporada)
    }

    /**
     * Obtiene las plataformas disponibles en España para un título concreto.
     *
     * @param idTmdb Identificador TMDB del título.
     * @param esSerie Indica si es serie o película.
     * @return Nombres comerciales de los proveedores en ES.
     * @throws Error si falla la consulta.
     */
    func obtenerProveedoresVisualizacion(idTmdb: Int, esSerie: Bool) async throws -> [String] {
        try await fuenteDetalles.obtenerProveedoresVisualizacion(idTmdb: idTmdb, esSerie: esSerie)
    }

    /**
     * Obtiene el identificador externo IMDb de una película o serie.
     *
     * @param idTmdb Identificador TMDB del título.
     * @param esSerie Indica si es serie o película.
     * @return IMDb ID ("tt...") o nil si no existe.
     * @throws Error si falla la consulta.
     */
    func obtenerIdImdb(idTmdb: Int, esSerie: Bool) async throws -> String? {
        try await fuenteDetalles.obtenerIdImdb(idTmdb: idTmdb, esSerie: esSerie)
    }
}
