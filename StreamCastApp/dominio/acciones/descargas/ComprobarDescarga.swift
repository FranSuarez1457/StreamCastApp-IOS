import Foundation

/// Caso de uso para comprobar si un título o episodio ya está descargado localmente y listo offline.
@MainActor
final class ComprobarDescarga {
    private let repositorio: RepositorioDescargas

    /**
     * Inicializa el caso de uso con el repositorio de descargas.
     *
     * @param repositorio Instancia RepositorioDescargas.
     */
    init(repositorio: RepositorioDescargas) {
        self.repositorio = repositorio
    }

    /**
     * Devuelve la EntidadDescarga completada y verificada en disco si existe.
     *
     * @param idMedio Identificador del contenido multimedia.
     * @return Instancia EntidadDescarga o nil si no está descargado.
     */
    func ejecutar(idMedio: String) -> EntidadDescarga? {
        repositorio.estaDescargado(idMedio: idMedio)
    }
}
