import Foundation

/// Caso de uso para resolver metadatos adicionales de un título a partir de su nombre cuando carece de ID TMDB.
final class ObtenerDetallesAdicionales {
    private let repositorio: RepositorioCatalogo

    /**
     * Inicializa el caso de uso con el repositorio de catálogo.
     *
     * @param repositorio Instancia RepositorioCatalogo.
     */
    init(repositorio: RepositorioCatalogo) {
        self.repositorio = repositorio
    }

    /**
     * Busca en TMDB la mejor coincidencia por título y tipo para enriquecer elementos heredados.
     *
     * @param titulo Nombre del título a localizar.
     * @param esSerie Indica si es serie o película.
     * @return ElementoMedia resuelto o nil si no se encuentra.
     */
    func ejecutar(titulo: String, esSerie: Bool) async -> ElementoMedia? {
        await repositorio.resolverElementoPorTitulo(titulo: titulo, esSerie: esSerie)
    }
}
