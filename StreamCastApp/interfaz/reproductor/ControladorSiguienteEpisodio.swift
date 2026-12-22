import Foundation

/// Controlador que delega en ObtenerStreamSiguienteEpisodio la precarga del siguiente capítulo y gestiona la cuenta atrás de 12 s.
@MainActor
final class ControladorSiguienteEpisodio: ObservableObject {
    @Published private(set) var datosSiguiente: DatosReproduccion? = nil
    @Published private(set) var tituloTarjeta: String = ""
    @Published private(set) var subtituloTarjeta: String = ""
    @Published private(set) var mostrarTarjeta: Bool = false
    @Published private(set) var segundosCuentaAtras: Int = 12

    private var canceladoPorUsuario = false
    private var tareaPreparacion: Task<Void, Never>? = nil
    private var tareaCuentaAtras: Task<Void, Never>? = nil

    /**
     * Reinicia el estado interno e inicia la búsqueda en segundo plano del siguiente capítulo mediante el caso de uso de dominio.
     *
     * @param actual Datos DatosReproduccion del episodio actualmente en reproducción.
     */
    func prepararSiAplica(desde actual: DatosReproduccion) {
        reiniciar()
        guard actual.tipoMedio == "serie" else { return }

        tareaPreparacion = Task { [weak self] in
            guard let self else { return }
            let deps = ContenedorDependencias.compartido
            let claveRd = deps.obtenerClaveRealDebridLocal.ejecutar()
            guard let resultado = await deps.obtenerStreamSiguienteEpisodio.ejecutar(desde: actual, claveRealDebrid: claveRd),
                  !Task.isCancelled else {
                return
            }

            self.datosSiguiente = resultado.datos
            self.tituloTarjeta = "T\(resultado.episodio.numeroTemporada) • E\(resultado.episodio.numeroEpisodio): \(resultado.episodio.titulo)"
            self.subtituloTarjeta = actual.tituloSerie ?? actual.titulo
        }
    }

    /**
     * Evalúa si debe mostrarse la tarjeta "SIGUIENTE EPISODIO" (últimos 35 segundos o reproducción finalizada) y arranca la cuenta atrás de 12 s.
     *
     * @param segundosActuales Posición actual en segundos.
     * @param segundosTotales Duración total conocida en segundos.
     * @param finalizado Indica si el reproductor ya alcanzó el final del episodio.
     * @param alReproducirSiguiente Bloque a ejecutar automáticamente cuando la cuenta atrás llega a 0.
     */
    func evaluarProgreso(
        segundosActuales: Double,
        segundosTotales: Double,
        finalizado: Bool,
        alReproducirSiguiente: @escaping (DatosReproduccion) -> Void
    ) {
        guard !canceladoPorUsuario, let datos = datosSiguiente else { return }

        let restantes = segundosTotales > 60 ? (segundosTotales - segundosActuales) : .greatestFiniteMagnitude
        let debeMostrar = finalizado || (restantes <= 35 && restantes >= 0)

        if debeMostrar && !mostrarTarjeta {
            mostrarTarjeta = true
            segundosCuentaAtras = 12
            iniciarCuentaAtras(datos: datos, alCompletar: alReproducirSiguiente)
        }
    }

    /**
     * Arranca el temporizador de 12 segundos que avanza automáticamente al siguiente episodio salvo cancelación del usuario.
     *
     * @param datos Paquete DatosReproduccion del siguiente capítulo.
     * @param alCompletar Bloque invocado cuando la cuenta atrás llega a cero.
     */
    private func iniciarCuentaAtras(datos: DatosReproduccion, alCompletar: @escaping (DatosReproduccion) -> Void) {
        tareaCuentaAtras?.cancel()
        tareaCuentaAtras = Task { [weak self] in
            guard let self else { return }
            while self.segundosCuentaAtras > 0 {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard !Task.isCancelled else { return }
                self.segundosCuentaAtras -= 1
            }
            guard !Task.isCancelled, !self.canceladoPorUsuario else { return }
            self.mostrarTarjeta = false
            alCompletar(datos)
        }
    }

    /**
     * Oculta la tarjeta y cancela la reproducción automática para el episodio en curso.
     */
    func cancelarCuentaAtras() {
        canceladoPorUsuario = true
        mostrarTarjeta = false
        tareaCuentaAtras?.cancel()
        tareaCuentaAtras = nil
    }

    /**
     * Limpia todas las tareas asíncronas y el estado interno al cambiar de episodio o cerrar el reproductor.
     */
    func reiniciar() {
        tareaPreparacion?.cancel()
        tareaPreparacion = nil
        tareaCuentaAtras?.cancel()
        tareaCuentaAtras = nil
        datosSiguiente = nil
        tituloTarjeta = ""
        subtituloTarjeta = ""
        mostrarTarjeta = false
        segundosCuentaAtras = 12
        canceladoPorUsuario = false
    }
}
