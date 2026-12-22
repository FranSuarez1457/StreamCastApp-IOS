import Foundation

/// Alias de compatibilidad hacia FuenteDatosLocalMedia.
typealias AlmacenLocal = FuenteDatosLocalMedia

/// Fuente de datos local respaldada por DaoMedia que aísla progreso, películas y episodios vistos por cuenta.
final class FuenteDatosLocalMedia {
    static let compartido = FuenteDatosLocalMedia()

    private let dao: DaoMedia
    private let fuenteDescargas: FuenteDatosLocalDescargas
    private let preferencias = UserDefaults.standard
    private let claveGlobalHeredada = "streamcast_local_media_entities_v1"
    private let prefijoClavePorCuenta = "streamcast_local_media_entities_v2_"

    /**
     * Inicializa la fuente de datos multimedia limpiando cachés globales heredadas (v1).
     *
     * @param dao Instancia DaoMedia para acceso a SQLite.
     * @param fuenteDescargas Fuente local de descargas para compatibilidad directa.
     */
    init(dao: DaoMedia = DaoMedia(), fuenteDescargas: FuenteDatosLocalDescargas = .compartido) {
        self.dao = dao
        self.fuenteDescargas = fuenteDescargas
        if preferencias.object(forKey: claveGlobalHeredada) != nil {
            preferencias.removeObject(forKey: claveGlobalHeredada)
        }
    }

    /**
     * Resuelve el identificador limpio de la cuenta activa y migra entidades antiguas desde UserDefaults hacia SQLite si existieran.
     *
     * @param idUsuario Identificador de usuario explícito; si es nil se consulta el guardado en la sesión actual.
     * @return Identificador de cuenta válido o nil si no existe sesión activa.
     */
    private func cuentaActiva(para idUsuario: String? = nil) -> String? {
        let uid = (idUsuario ?? preferencias.string(forKey: "sb_user_id"))?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let uid, !uid.isEmpty else { return nil }

        let claveHeredada = "\(prefijoClavePorCuenta)\(uid)"
        if let datos = preferencias.data(forKey: claveHeredada),
           let diccionarioHeredado = try? JSONDecoder().decode([String: EntidadMedia].self, from: datos) {
            if dao.obtenerTodas(idCuenta: uid).isEmpty && !diccionarioHeredado.isEmpty {
                dao.reemplazarTodas(diccionarioHeredado, idCuenta: uid)
            }
            preferencias.removeObject(forKey: claveHeredada)
        }
        return uid
    }

    /**
     * Recupera desde SQLite el diccionario de entidades multimedia locales pertenecientes exclusivamente a la cuenta indicada.
     *
     * @param idUsuario Identificador de usuario opcional (por defecto usa la sesión activa).
     * @return Diccionario indexado por idMedio con las EntidadMedia guardadas, o vacío si no hay sesión.
     */
    func cargarEntidadesMultimedia(para idUsuario: String? = nil) -> [String: EntidadMedia] {
        guard let uid = cuentaActiva(para: idUsuario) else { return [:] }
        return dao.obtenerTodas(idCuenta: uid)
    }

    /**
     * Reemplaza en SQLite el diccionario de entidades locales bajo la cuenta exclusiva indicada.
     *
     * @param diccionario Diccionario de EntidadMedia indexado por idMedio.
     * @param idUsuario Identificador de usuario opcional (por defecto usa la sesión activa).
     */
    func guardarEntidadesMultimedia(_ diccionario: [String: EntidadMedia], para idUsuario: String? = nil) {
        guard let uid = cuentaActiva(para: idUsuario) else { return }
        dao.reemplazarTodas(diccionario, idCuenta: uid)
    }

    /**
     * Elimina por completo la caché local de progreso de reproducción para una cuenta concreta en SQLite.
     *
     * @param idUsuario Identificador de usuario cuya caché local se desea vaciar.
     */
    func limpiarEntidadesMultimedia(para idUsuario: String) {
        let limpio = idUsuario.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !limpio.isEmpty else { return }
        dao.limpiarCuenta(idCuenta: limpio)
        preferencias.removeObject(forKey: "\(prefijoClavePorCuenta)\(limpio)")
    }

    /**
     * Obtiene el registro local de un medio concreto perteneciente a la cuenta activa.
     *
     * @param id Identificador idMedio del contenido multimedia.
     * @param idUsuario Identificador de usuario opcional (por defecto usa la sesión activa).
     * @return Entidad EntidadMedia encontrada, o nil si no existe registro local.
     */
    func obtenerMedio(porId id: String, para idUsuario: String? = nil) -> EntidadMedia? {
        cargarEntidadesMultimedia(para: idUsuario)[id]
    }

    /**
     * Inserta o actualiza una entidad multimedia local dentro de SQLite para la cuenta activa.
     *
     * @param entidad Entidad EntidadMedia a guardar o sobreescribir.
     * @param idUsuario Identificador de usuario opcional (por defecto usa la sesión activa).
     */
    func guardarMedio(_ entidad: EntidadMedia, para idUsuario: String? = nil) {
        guard let uid = cuentaActiva(para: idUsuario) else { return }
        dao.guardar(entidad, idCuenta: uid)
    }

    /**
     * Devuelve la lista de títulos elegibles para Continuar viendo de la cuenta activa ordenados por última reproducción.
     *
     * @param idUsuario Identificador de usuario opcional (por defecto usa la sesión activa).
     * @return Arreglo de EntidadMedia no vistos con progreso mayor a 5 segundos o 1 minuto.
     */
    func obtenerListaContinuarViendo(para idUsuario: String? = nil) -> [EntidadMedia] {
        cargarEntidadesMultimedia(para: idUsuario).values
            .filter { $0.esElegibleContinuarViendo }
            .sorted { $0.marcaTiempoUltimoVisto > $1.marcaTiempoUltimoVisto }
    }

    /**
     * Restablece a cero la posición guardada de un título para retirarlo de la fila Continuar viendo de la cuenta activa.
     *
     * @param idMedio Identificador del contenido multimedia a limpiar.
     * @param idUsuario Identificador de usuario opcional (por defecto usa la sesión activa).
     */
    func quitarDeContinuarViendo(idMedio: String, para idUsuario: String? = nil) {
        guard let uid = cuentaActiva(para: idUsuario) else { return }
        if var existente = dao.obtenerTodas(idCuenta: uid)[idMedio] {
            existente.posicionActualMs = 0
            existente.minutoActual = 0
            existente.duracionMs = 0
            existente.temporada = nil
            existente.episodio = nil
            dao.guardar(existente, idCuenta: uid)
        }
    }

    /**
     * Delega la carga de descargas locales en FuenteDatosLocalDescargas.
     *
     * @return Arreglo de EntidadDescarga almacenados.
     */
    func cargarDescargas() -> [EntidadDescarga] {
        fuenteDescargas.cargarDescargas()
    }

    /**
     * Delega el guardado de descargas locales en FuenteDatosLocalDescargas.
     *
     * @param elementos Arreglo actualizado de EntidadDescarga a persistir.
     */
    func guardarDescargas(_ elementos: [EntidadDescarga]) {
        fuenteDescargas.guardarDescargas(elementos)
    }

    /**
     * Marca o desmarca un episodio concreto como visto para la cuenta activa dentro de SQLite.
     *
     * @param idEpisodio Identificador canónico del episodio (por ejemplo, "1399_s1_e1").
     * @param visto true para marcarlo como visto; false para retirar la marca.
     * @param idUsuario Identificador de usuario opcional (por defecto usa la sesión activa).
     */
    func establecerEpisodioVisto(idEpisodio: String, visto: Bool, para idUsuario: String? = nil) {
        guard let uid = cuentaActiva(para: idUsuario) else { return }
        if visto {
            dao.marcarEpisodioVisto(idEpisodio: idEpisodio, idCuenta: uid)
        } else {
            dao.desmarcarEpisodioVisto(idEpisodio: idEpisodio, idCuenta: uid)
        }
    }

    /**
     * Comprueba si un episodio concreto está marcado como visto por la cuenta activa.
     *
     * @param idEpisodio Identificador canónico del episodio.
     * @param idUsuario Identificador de usuario opcional (por defecto usa la sesión activa).
     * @return true si el episodio consta como visto; false en caso contrario.
     */
    func esEpisodioVisto(idEpisodio: String, para idUsuario: String? = nil) -> Bool {
        obtenerEpisodiosVistos(para: idUsuario).contains(idEpisodio)
    }

    /**
     * Obtiene el conjunto de todos los episodios marcados como vistos por la cuenta activa.
     *
     * @param idUsuario Identificador de usuario opcional (por defecto usa la sesión activa).
     * @return Conjunto Set de identificadores de episodios vistos.
     */
    func obtenerEpisodiosVistos(para idUsuario: String? = nil) -> Set<String> {
        guard let uid = cuentaActiva(para: idUsuario) else { return [] }
        return dao.obtenerEpisodiosVistos(idCuenta: uid)
    }
}
