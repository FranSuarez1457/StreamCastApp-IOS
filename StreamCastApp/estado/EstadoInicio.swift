import Foundation

/// Estado compartido para la pantalla Inicio que orquesta los casos de uso de catálogo, progreso y personalización.
@MainActor
final class EstadoInicio: ObservableObject {
    static let compartido = EstadoInicio()

    @Published var bannerTendencias: [ElementoMedia] = []
    @Published var etiquetaBanner: String = "TENDENCIAS HOY"
    @Published var peliculasPopulares: [ElementoMedia] = []
    @Published var seriesPopulares: [ElementoMedia] = []
    @Published var peliculasMejorValoradas: [ElementoMedia] = []
    @Published var continuarViendo: [EntidadMedia] = []
    @Published var recomendadosParaTi: [ElementoMedia] = []
    @Published var filasPorqueViste: [FilaRecomendacionInicio] = []
    @Published var recomendacionesListas: [FilaRecomendacionInicio] = []
    @Published var haCargado = false
    @Published var estaCargando = false
    @Published var mensajeError: String? = nil

    /**
     * Inicializador privado para garantizar el patrón singleton en EstadoInicio.
     */
    private init() {}

    /**
     * Carga en paralelo las secciones de la pantalla Inicio mediante ContenedorDependencias y MotorRecomendacionesInicio.
     *
     * @param forzar Si es true fuerza la recarga completa desde TMDB aunque ya existan datos cargados.
     */
    func cargarSiEsNecesario(forzar: Bool = false) async {
        if haCargado && !forzar {
            await actualizarContinuarViendo()
            return
        }
        estaCargando = true
        mensajeError = nil

        let deps = ContenedorDependencias.compartido
        do {
            async let tareaTendencias = deps.obtenerMixInicio.ejecutar()
            async let tareaPeliculas = deps.obtenerPeliculasTendencia.ejecutar(pagina: 1)
            async let tareaSeries = deps.obtenerSeriesTendencia.ejecutar(pagina: 1)
            async let tareaAclamadas = deps.obtenerPeliculasMejorValoradas.ejecutar(pagina: 1)
            async let tareaContinuarViendo = deps.obtenerContinuarViendo.ejecutar()
            async let tareaVistos = try? deps.obtenerVistos.ejecutar()
            async let tareaFavoritos = try? deps.obtenerFavoritos.ejecutar()
            async let tareaListas = try? deps.obtenerListasUsuario.ejecutar()

            let (tendencias, peliculas, series, aclamadas, continuarViendoLista, vistos, favoritos, listas) = try await (
                tareaTendencias, tareaPeliculas, tareaSeries, tareaAclamadas,
                tareaContinuarViendo, tareaVistos, tareaFavoritos, tareaListas
            )

            self.peliculasPopulares = peliculas
            self.seriesPopulares = series
            self.peliculasMejorValoradas = aclamadas
            self.continuarViendo = continuarViendoLista

            let personalizacion = await MotorRecomendacionesInicio.generarPersonalizacion(
                vistos: vistos ?? [],
                favoritos: favoritos ?? [],
                listas: listas ?? []
            )
            self.recomendadosParaTi = personalizacion.recomendadosParaTi
            self.filasPorqueViste = personalizacion.filasPorqueViste
            self.recomendacionesListas = personalizacion.recomendacionesListas

            let banner = MotorRecomendacionesInicio.construirBannerPersonalizado(
                tendencias: tendencias,
                recomendados: personalizacion.recomendadosParaTi
            )
            self.bannerTendencias = banner.elementos
            self.etiquetaBanner = banner.etiqueta

            self.haCargado = true
        } catch {
            self.mensajeError = GestorIdioma.compartido.texto("No se pudo conectar con TMDB. Revisa tu conexión.")
        }
        estaCargando = false
    }

    /**
     * Actualiza únicamente la fila "Continuar viendo" mediante el caso de uso ObtenerContinuarViendo.
     */
    func actualizarContinuarViendo() async {
        self.continuarViendo = await ContenedorDependencias.compartido.obtenerContinuarViendo.ejecutar()
    }

    /**
     * Limpia los datos específicos de la cuenta en Inicio al cerrar sesión o cambiar de usuario.
     */
    func reiniciarPorCambioCuenta() {
        continuarViendo = []
        recomendadosParaTi = []
        filasPorqueViste = []
        recomendacionesListas = []
        etiquetaBanner = "TENDENCIAS HOY"
        haCargado = false
        mensajeError = nil
    }
}
