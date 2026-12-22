import Foundation

/// Objeto de acceso a datos (DAO) dedicado a las tablas entidades_multimedia y episodios_vistos en BaseDatosApp.
final class DaoMedia {
    private let baseDatos: BaseDatosApp

    /**
     * Inicializa el DAO multimedia inyectando la instancia de base de datos SQLite3.
     *
     * @param baseDatos Instancia BaseDatosApp compartida.
     */
    init(baseDatos: BaseDatosApp = .compartido) {
        self.baseDatos = baseDatos
    }

    /**
     * Obtiene todas las entidades multimedia almacenadas para una cuenta concreta.
     *
     * @param idCuenta Identificador único de la cuenta propietaria.
     * @return Diccionario de EntidadMedia indexado por idMedio.
     */
    func obtenerTodas(idCuenta: String) -> [String: EntidadMedia] {
        baseDatos.obtenerEntidades(idCuenta: idCuenta)
    }

    /**
     * Inserta o actualiza una entidad multimedia individual para la cuenta indicada.
     *
     * @param entidad Instancia EntidadMedia a persistir.
     * @param idCuenta Identificador único de la cuenta propietaria.
     */
    func guardar(_ entidad: EntidadMedia, idCuenta: String) {
        baseDatos.guardarEntidad(entidad, idCuenta: idCuenta)
    }

    /**
     * Reemplaza de forma atómica todas las entidades multimedia de una cuenta.
     *
     * @param entidades Diccionario completo de EntidadMedia indexado por idMedio.
     * @param idCuenta Identificador único de la cuenta propietaria.
     */
    func reemplazarTodas(_ entidades: [String: EntidadMedia], idCuenta: String) {
        baseDatos.reemplazarEntidades(entidades, idCuenta: idCuenta)
    }

    /**
     * Elimina todas las entidades multimedia guardadas localmente para una cuenta.
     *
     * @param idCuenta Identificador de la cuenta a limpiar.
     */
    func limpiarCuenta(idCuenta: String) {
        baseDatos.limpiarEntidades(idCuenta: idCuenta)
    }

    /**
     * Registra un episodio concreto como visto para la cuenta indicada.
     *
     * @param idEpisodio Identificador canónico del episodio.
     * @param idCuenta Identificador único de la cuenta propietaria.
     */
    func marcarEpisodioVisto(idEpisodio: String, idCuenta: String) {
        baseDatos.marcarEpisodioVisto(idEpisodio: idEpisodio, idCuenta: idCuenta)
    }

    /**
     * Retira la marca de visto de un episodio concreto para la cuenta indicada.
     *
     * @param idEpisodio Identificador canónico del episodio.
     * @param idCuenta Identificador único de la cuenta propietaria.
     */
    func desmarcarEpisodioVisto(idEpisodio: String, idCuenta: String) {
        baseDatos.desmarcarEpisodioVisto(idEpisodio: idEpisodio, idCuenta: idCuenta)
    }

    /**
     * Devuelve el conjunto de identificadores de episodios marcados como vistos por una cuenta.
     *
     * @param idCuenta Identificador único de la cuenta propietaria.
     * @return Conjunto Set de identificadores de episodios vistos.
     */
    func obtenerEpisodiosVistos(idCuenta: String) -> Set<String> {
        baseDatos.obtenerEpisodiosVistos(idCuenta: idCuenta)
    }
}
