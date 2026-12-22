import Foundation

/// Caso de uso para obtener sincronizada la fila Continuar viendo y consultar posiciones guardadas de reanudación.
@MainActor
final class ObtenerContinuarViendo {
    private let repositorio: RepositorioContinuarViendo

    /**
     * Inicializa el caso de uso con el repositorio de progreso.
     *
     * @param repositorio Instancia RepositorioContinuarViendo.
     */
    init(repositorio: RepositorioContinuarViendo) {
        self.repositorio = repositorio
    }

    /**
     * Devuelve el listado sincronizado de Continuar viendo para la cuenta activa.
     *
     * @return Arreglo de EntidadMedia ordenado por última visualización.
     */
    func ejecutar() async -> [EntidadMedia] {
        await repositorio.obtenerContinuarViendoSincronizado()
    }

    /**
     * Recupera el punto de reanudación exacto en milisegundos para una película o episodio.
     *
     * @param idMedio Identificador del título.
     * @param temporada Número de temporada opcional.
     * @param episodio Número de episodio opcional.
     * @return Milisegundos desde los que reanudar (0 si no hay progreso válido).
     */
    func obtenerPosicionGuardadaMs(idMedio: String, temporada: Int? = nil, episodio: Int? = nil) async -> Int64 {
        await repositorio.obtenerPosicionGuardadaMs(idMedio: idMedio, temporada: temporada, episodio: episodio)
    }
}
