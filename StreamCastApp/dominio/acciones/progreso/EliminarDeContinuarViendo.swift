import Foundation

/// Caso de uso para retirar un título de la sección Continuar viendo en SQLite y Supabase.
@MainActor
final class EliminarDeContinuarViendo {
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
     * Elimina el título de Continuar viendo para la cuenta activa.
     *
     * @param idMedio Identificador del contenido a retirar.
     */
    func ejecutar(idMedio: String) async {
        await repositorio.quitarDeContinuarViendo(idMedio: idMedio)
    }
}
