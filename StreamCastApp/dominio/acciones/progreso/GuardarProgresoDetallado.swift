import Foundation

/// Caso de uso para persistir el minuto y milisegundo exactos de reproducción en SQLite y Supabase.
@MainActor
final class GuardarProgresoDetallado {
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
     * Guarda la posición detallada de reproducción para la cuenta activa.
     *
     * @param idMedio Identificador del contenido multimedia.
     * @param titulo Título visible del contenido.
     * @param urlPoster URL del póster.
     * @param urlVideo URL del stream reproducido.
     * @param tipoMedio Tipo ("movie" o "serie").
     * @param posicionMs Posición actual en milisegundos.
     * @param duracionMs Duración total en milisegundos.
     * @param temporada Temporada opcional (para series).
     * @param episodio Episodio opcional (para series).
     */
    func ejecutar(
        idMedio: String,
        titulo: String,
        urlPoster: String,
        urlVideo: String,
        tipoMedio: String,
        posicionMs: Int64,
        duracionMs: Int64,
        temporada: Int? = nil,
        episodio: Int? = nil
    ) async {
        await repositorio.guardarProgresoDetallado(
            idMedio: idMedio,
            titulo: titulo,
            urlPoster: urlPoster,
            urlVideo: urlVideo,
            tipoMedio: tipoMedio,
            posicionMs: posicionMs,
            duracionMs: duracionMs,
            temporada: temporada,
            episodio: episodio
        )
    }
}
