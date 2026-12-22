import Foundation

/// Caso de uso para validar cuota/espacio e iniciar una descarga offline en segundo plano.
@MainActor
final class IniciarDescarga {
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
     * Encola o arranca la descarga HTTP del vídeo indicado respetando el pool concurrente de 2 tareas.
     *
     * @param idMedio Identificador del contenido.
     * @param titulo Título visible.
     * @param subtexto Calidad e idioma.
     * @param urlPoster URL del póster.
     * @param urlVideo URL directa del archivo de vídeo.
     * @param tipo Tipo de medio ("MOVIE" o "SERIE").
     * @return Result indicando éxito o el error de validación ocurrido.
     */
    func ejecutar(idMedio: String, titulo: String, subtexto: String?, urlPoster: String?, urlVideo: String, tipo: String = "MOVIE") -> Result<Void, Error> {
        repositorio.iniciarDescarga(idMedio: idMedio, titulo: titulo, subtexto: subtexto, urlPoster: urlPoster, urlVideo: urlVideo, tipo: tipo)
    }
}
