import Foundation

/// Contenedor centralizado de inyección de dependencias que instancia los 9 repositorios y los 50 casos de uso del dominio.
@MainActor
final class ContenedorDependencias {
    static let compartido = ContenedorDependencias()

    // MARK: - Repositorios
    let repositorioAutenticacion: RepositorioAutenticacion
    let repositorioCatalogo: RepositorioCatalogo
    let repositorioContinuarViendo: RepositorioContinuarViendo
    let repositorioDescargas: RepositorioDescargas
    let repositorioFavoritos: RepositorioFavoritos
    let repositorioListasUsuario: RepositorioListasUsuario
    let repositorioRealDebrid: RepositorioRealDebrid
    let repositorioStreams: RepositorioStreams
    let repositorioVistos: RepositorioVistos

    // MARK: - Acciones de Autenticación
    let cerrarSesion: CerrarSesion
    let comprobarSesionActiva: ComprobarSesionActiva
    let iniciarSesion: IniciarSesion
    let obtenerUsuarioActual: ObtenerUsuarioActual
    let registrarse: Registrarse

    // MARK: - Acciones de Catálogo
    let buscarContenido: BuscarContenido
    let obtenerCatalogoGeneral: ObtenerCatalogoGeneral
    let obtenerCatalogoPlataforma: ObtenerCatalogoPlataforma
    let obtenerColeccionExplorar: ObtenerColeccionExplorar
    let obtenerDetallesAdicionales: ObtenerDetallesAdicionales
    let obtenerDetallesCompletosPelicula: ObtenerDetallesCompletosPelicula
    let obtenerDetallesSerie: ObtenerDetallesSerie
    let obtenerEpisodiosTemporada: ObtenerEpisodiosTemporada
    let obtenerIdImdb: ObtenerIdImdb
    let obtenerMixInicio: ObtenerMixInicio
    let obtenerPeliculasMejorValoradas: ObtenerPeliculasMejorValoradas
    let obtenerPeliculasTendencia: ObtenerPeliculasTendencia
    let obtenerProveedoresStreaming: ObtenerProveedoresStreaming
    let obtenerRecomendaciones: ObtenerRecomendaciones
    let obtenerSeriesTendencia: ObtenerSeriesTendencia
    let obtenerSimilares: ObtenerSimilares

    // MARK: - Acciones de Descargas
    let comprobarDescarga: ComprobarDescarga
    let eliminarDescarga: EliminarDescarga
    let iniciarDescarga: IniciarDescarga
    let obtenerDescargas: ObtenerDescargas

    // MARK: - Acciones de Favoritos
    let agregarFavorito: AgregarFavorito
    let eliminarFavorito: EliminarFavorito
    let obtenerFavoritos: ObtenerFavoritos

    // MARK: - Acciones de Listas
    let agregarElementoALista: AgregarElementoALista
    let crearListaUsuario: CrearListaUsuario
    let eliminarElementoDeLista: EliminarElementoDeLista
    let eliminarListaUsuario: EliminarListaUsuario
    let obtenerElementosLista: ObtenerElementosLista
    let obtenerListaCompartida: ObtenerListaCompartida
    let obtenerListasUsuario: ObtenerListasUsuario

    // MARK: - Acciones de Progreso
    let eliminarDeContinuarViendo: EliminarDeContinuarViendo
    let guardarProgresoDetallado: GuardarProgresoDetallado
    let obtenerContinuarViendo: ObtenerContinuarViendo

    // MARK: - Acciones de Real-Debrid
    let guardarClaveRealDebrid: GuardarClaveRealDebrid
    let obtenerClaveRealDebrid: ObtenerClaveRealDebrid
    let obtenerClaveRealDebridLocal: ObtenerClaveRealDebridLocal

    // MARK: - Acciones de Streams
    let obtenerStreams: ObtenerStreams
    let obtenerStreamSiguienteEpisodio: ObtenerStreamSiguienteEpisodio
    let obtenerStreamsPersonalizados: ObtenerStreamsPersonalizados
    let resolverTorrentRealDebrid: ResolverTorrentRealDebrid

    // MARK: - Acciones de Vistos
    let desmarcarComoVisto: DesmarcarComoVisto
    let marcarComoVisto: MarcarComoVisto
    let marcarEpisodioVistoLocal: MarcarEpisodioVistoLocal
    let marcarPeliculaVistaLocal: MarcarPeliculaVistaLocal
    let obtenerVistos: ObtenerVistos

    /**
     * Inicializador privado que ensambla todos los repositorios y casos de uso del grafo de dependencias de la aplicación.
     */
    private init() {
        let repAuth = RepositorioAutenticacion()
        let repCat = RepositorioCatalogo.compartido
        let repProg = RepositorioContinuarViendo.compartido
        let repDesc = RepositorioDescargas.compartido
        let repFav = RepositorioFavoritos.compartido
        let repList = RepositorioListasUsuario.compartido
        let repRd = RepositorioRealDebrid.compartido
        let repStr = RepositorioStreams.compartido
        let repVist = RepositorioVistos.compartido

        self.repositorioAutenticacion = repAuth
        self.repositorioCatalogo = repCat
        self.repositorioContinuarViendo = repProg
        self.repositorioDescargas = repDesc
        self.repositorioFavoritos = repFav
        self.repositorioListasUsuario = repList
        self.repositorioRealDebrid = repRd
        self.repositorioStreams = repStr
        self.repositorioVistos = repVist

        self.cerrarSesion = CerrarSesion(repositorio: repAuth)
        self.comprobarSesionActiva = ComprobarSesionActiva(repositorio: repAuth)
        self.iniciarSesion = IniciarSesion(repositorio: repAuth)
        self.obtenerUsuarioActual = ObtenerUsuarioActual(repositorio: repAuth)
        self.registrarse = Registrarse(repositorio: repAuth)

        self.buscarContenido = BuscarContenido(repositorio: repCat)
        self.obtenerCatalogoGeneral = ObtenerCatalogoGeneral(repositorio: repCat)
        self.obtenerCatalogoPlataforma = ObtenerCatalogoPlataforma(repositorio: repCat)
        self.obtenerColeccionExplorar = ObtenerColeccionExplorar(repositorio: repCat)
        self.obtenerDetallesAdicionales = ObtenerDetallesAdicionales(repositorio: repCat)
        self.obtenerDetallesCompletosPelicula = ObtenerDetallesCompletosPelicula(repositorio: repCat)
        self.obtenerDetallesSerie = ObtenerDetallesSerie(repositorio: repCat)
        self.obtenerEpisodiosTemporada = ObtenerEpisodiosTemporada(repositorio: repCat)
        self.obtenerIdImdb = ObtenerIdImdb(repositorio: repCat)
        self.obtenerMixInicio = ObtenerMixInicio(repositorio: repCat)
        self.obtenerPeliculasMejorValoradas = ObtenerPeliculasMejorValoradas(repositorio: repCat)
        self.obtenerPeliculasTendencia = ObtenerPeliculasTendencia(repositorio: repCat)
        self.obtenerProveedoresStreaming = ObtenerProveedoresStreaming(repositorio: repCat)
        self.obtenerRecomendaciones = ObtenerRecomendaciones(repositorio: repCat)
        self.obtenerSeriesTendencia = ObtenerSeriesTendencia(repositorio: repCat)
        self.obtenerSimilares = ObtenerSimilares(repositorio: repCat)

        self.comprobarDescarga = ComprobarDescarga(repositorio: repDesc)
        self.eliminarDescarga = EliminarDescarga(repositorio: repDesc)
        self.iniciarDescarga = IniciarDescarga(repositorio: repDesc)
        self.obtenerDescargas = ObtenerDescargas(repositorio: repDesc)

        self.agregarFavorito = AgregarFavorito(repositorio: repFav)
        self.eliminarFavorito = EliminarFavorito(repositorio: repFav)
        self.obtenerFavoritos = ObtenerFavoritos(repositorio: repFav)

        self.agregarElementoALista = AgregarElementoALista(repositorio: repList)
        self.crearListaUsuario = CrearListaUsuario(repositorio: repList)
        self.eliminarElementoDeLista = EliminarElementoDeLista(repositorio: repList)
        self.eliminarListaUsuario = EliminarListaUsuario(repositorio: repList)
        self.obtenerElementosLista = ObtenerElementosLista(repositorio: repList)
        self.obtenerListaCompartida = ObtenerListaCompartida(repositorio: repList)
        self.obtenerListasUsuario = ObtenerListasUsuario(repositorio: repList)

        self.eliminarDeContinuarViendo = EliminarDeContinuarViendo(repositorio: repProg)
        self.guardarProgresoDetallado = GuardarProgresoDetallado(repositorio: repProg)
        self.obtenerContinuarViendo = ObtenerContinuarViendo(repositorio: repProg)

        self.guardarClaveRealDebrid = GuardarClaveRealDebrid(repositorio: repRd)
        self.obtenerClaveRealDebrid = ObtenerClaveRealDebrid(repositorio: repRd)
        self.obtenerClaveRealDebridLocal = ObtenerClaveRealDebridLocal(repositorio: repRd)

        self.obtenerStreams = ObtenerStreams(repositorio: repStr)
        self.obtenerStreamSiguienteEpisodio = ObtenerStreamSiguienteEpisodio(repositorioCatalogo: repCat, repositorioStreams: repStr)
        self.obtenerStreamsPersonalizados = ObtenerStreamsPersonalizados(repositorio: repStr)
        self.resolverTorrentRealDebrid = ResolverTorrentRealDebrid(repositorio: repStr)

        self.desmarcarComoVisto = DesmarcarComoVisto(repositorio: repVist)
        self.marcarComoVisto = MarcarComoVisto(repositorio: repVist)
        self.marcarEpisodioVistoLocal = MarcarEpisodioVistoLocal(repositorio: repVist)
        self.marcarPeliculaVistaLocal = MarcarPeliculaVistaLocal(repositorio: repVist)
        self.obtenerVistos = ObtenerVistos(repositorio: repVist)
    }
}
