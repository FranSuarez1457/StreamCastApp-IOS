import Foundation
import SQLite3

/// Motor de persistencia relacional SQLite3 nativo que reemplaza a UserDefaults para entidades multimedia, descargas y episodios vistos.
final class BaseDatosApp {
    static let compartido = BaseDatosApp()

    private let cola = DispatchQueue(label: "com.streamcastapp.sqlite", qos: .utility)
    private var db: OpaquePointer?
    private let transitorioSQLite = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

    /**
     * Inicializador privado que abre la base de datos local `StreamCastApp.sqlite` y crea sus tablas si no existen.
     */
    private init() {
        cola.sync {
            abrirYConfigurarTablas()
        }
    }

    /**
     * Cierra de forma limpia el puntero SQLite3 cuando la instancia es liberada.
     */
    deinit {
        if let db {
            sqlite3_close(db)
        }
    }

    /**
     * Abre el archivo SQLite dentro de Application Support y ejecuta la creación idempotente del esquema.
     */
    private func abrirYConfigurarTablas() {
        let gestor = FileManager.default
        let base = gestor.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? gestor.urls(for: .documentDirectory, in: .userDomainMask)[0]
        if !gestor.fileExists(atPath: base.path) {
            try? gestor.createDirectory(at: base, withIntermediateDirectories: true)
        }
        let rutaArchivo = base.appendingPathComponent("StreamCastApp.sqlite").path

        guard sqlite3_open(rutaArchivo, &db) == SQLITE_OK else {
            return
        }

        let esquema = """
        PRAGMA journal_mode=WAL;
        CREATE TABLE IF NOT EXISTS entidades_multimedia (
            id_cuenta TEXT NOT NULL,
            id_medio TEXT NOT NULL,
            datos_json TEXT NOT NULL,
            marca_tiempo INTEGER NOT NULL DEFAULT 0,
            PRIMARY KEY (id_cuenta, id_medio)
        );
        CREATE TABLE IF NOT EXISTS descargas (
            id_descarga INTEGER PRIMARY KEY,
            datos_json TEXT NOT NULL,
            creado_en INTEGER NOT NULL DEFAULT 0
        );
        CREATE TABLE IF NOT EXISTS episodios_vistos (
            id_cuenta TEXT NOT NULL,
            id_episodio TEXT NOT NULL,
            marcado_en INTEGER NOT NULL DEFAULT 0,
            PRIMARY KEY (id_cuenta, id_episodio)
        );
        """
        sqlite3_exec(db, esquema, nil, nil, nil)
    }

    /**
     * Inserta o actualiza una entidad multimedia local asociada a una cuenta específica.
     *
     * @param entidad Instancia EntidadMultimediaLocal a persistir.
     * @param idCuenta Identificador único de la cuenta propietaria.
     */
    func guardarEntidad(_ entidad: EntidadMultimediaLocal, idCuenta: String) {
        guard let datos = try? JSONEncoder().encode(entidad),
              let json = String(data: datos, encoding: .utf8) else { return }

        cola.sync {
            guard let db else { return }
            let sql = """
            INSERT OR REPLACE INTO entidades_multimedia (id_cuenta, id_medio, datos_json, marca_tiempo)
            VALUES (?, ?, ?, ?);
            """
            var sentencia: OpaquePointer?
            if sqlite3_prepare_v2(db, sql, -1, &sentencia, nil) == SQLITE_OK {
                sqlite3_bind_text(sentencia, 1, idCuenta, -1, transitorioSQLite)
                sqlite3_bind_text(sentencia, 2, entidad.idMedio, -1, transitorioSQLite)
                sqlite3_bind_text(sentencia, 3, json, -1, transitorioSQLite)
                sqlite3_bind_int64(sentencia, 4, entidad.marcaTiempoUltimoVisto)
                sqlite3_step(sentencia)
            }
            sqlite3_finalize(sentencia)
        }
    }

    /**
     * Reemplaza de forma atómica todo el mapa de entidades multimedia de una cuenta dentro de SQLite.
     *
     * @param entidades Diccionario de EntidadMultimediaLocal indexado por idMedio.
     * @param idCuenta Identificador único de la cuenta propietaria.
     */
    func reemplazarEntidades(_ entidades: [String: EntidadMultimediaLocal], idCuenta: String) {
        cola.sync {
            guard let db else { return }
            sqlite3_exec(db, "BEGIN TRANSACTION;", nil, nil, nil)

            let sqlBorrar = "DELETE FROM entidades_multimedia WHERE id_cuenta = ?;"
            var sentenciaBorrar: OpaquePointer?
            if sqlite3_prepare_v2(db, sqlBorrar, -1, &sentenciaBorrar, nil) == SQLITE_OK {
                sqlite3_bind_text(sentenciaBorrar, 1, idCuenta, -1, transitorioSQLite)
                sqlite3_step(sentenciaBorrar)
            }
            sqlite3_finalize(sentenciaBorrar)

            let sqlInsertar = """
            INSERT OR REPLACE INTO entidades_multimedia (id_cuenta, id_medio, datos_json, marca_tiempo)
            VALUES (?, ?, ?, ?);
            """
            var sentenciaInsertar: OpaquePointer?
            if sqlite3_prepare_v2(db, sqlInsertar, -1, &sentenciaInsertar, nil) == SQLITE_OK {
                let codificador = JSONEncoder()
                for (_, entidad) in entidades {
                    guard let datos = try? codificador.encode(entidad),
                          let json = String(data: datos, encoding: .utf8) else { continue }
                    sqlite3_reset(sentenciaInsertar)
                    sqlite3_clear_bindings(sentenciaInsertar)
                    sqlite3_bind_text(sentenciaInsertar, 1, idCuenta, -1, transitorioSQLite)
                    sqlite3_bind_text(sentenciaInsertar, 2, entidad.idMedio, -1, transitorioSQLite)
                    sqlite3_bind_text(sentenciaInsertar, 3, json, -1, transitorioSQLite)
                    sqlite3_bind_int64(sentenciaInsertar, 4, entidad.marcaTiempoUltimoVisto)
                    sqlite3_step(sentenciaInsertar)
                }
            }
            sqlite3_finalize(sentenciaInsertar)

            sqlite3_exec(db, "COMMIT;", nil, nil, nil)
        }
    }

    /**
     * Recupera todas las entidades multimedia almacenadas para una cuenta concreta.
     *
     * @param idCuenta Identificador único de la cuenta propietaria.
     * @return Diccionario indexado por idMedio con las EntidadMultimediaLocal encontradas.
     */
    func obtenerEntidades(idCuenta: String) -> [String: EntidadMultimediaLocal] {
        cola.sync {
            guard let db else { return [:] }
            var resultado: [String: EntidadMultimediaLocal] = [:]
            let sql = "SELECT id_medio, datos_json FROM entidades_multimedia WHERE id_cuenta = ?;"
            var sentencia: OpaquePointer?
            if sqlite3_prepare_v2(db, sql, -1, &sentencia, nil) == SQLITE_OK {
                sqlite3_bind_text(sentencia, 1, idCuenta, -1, transitorioSQLite)
                let decodificador = JSONDecoder()
                while sqlite3_step(sentencia) == SQLITE_ROW {
                    if let cId = sqlite3_column_text(sentencia, 0),
                       let cJson = sqlite3_column_text(sentencia, 1) {
                        let idMedio = String(cString: cId)
                        let json = String(cString: cJson)
                        if let datos = json.data(using: .utf8),
                           let entidad = try? decodificador.decode(EntidadMultimediaLocal.self, from: datos) {
                            resultado[idMedio] = entidad
                        }
                    }
                }
            }
            sqlite3_finalize(sentencia)
            return resultado
        }
    }

    /**
     * Elimina todas las entidades multimedia guardadas para una cuenta concreta.
     *
     * @param idCuenta Identificador de cuenta cuya tabla local se desea vaciar.
     */
    func limpiarEntidades(idCuenta: String) {
        cola.sync {
            guard let db else { return }
            let sql = "DELETE FROM entidades_multimedia WHERE id_cuenta = ?;"
            var sentencia: OpaquePointer?
            if sqlite3_prepare_v2(db, sql, -1, &sentencia, nil) == SQLITE_OK {
                sqlite3_bind_text(sentencia, 1, idCuenta, -1, transitorioSQLite)
                sqlite3_step(sentencia)
            }
            sqlite3_finalize(sentencia)
        }
    }

    /**
     * Reemplaza de forma atómica el listado completo de descargas persistidas en SQLite.
     *
     * @param descargas Arreglo actualizado de ElementoDescarga a guardar.
     */
    func reemplazarDescargas(_ descargas: [ElementoDescarga]) {
        cola.sync {
            guard let db else { return }
            sqlite3_exec(db, "BEGIN TRANSACTION;", nil, nil, nil)
            sqlite3_exec(db, "DELETE FROM descargas;", nil, nil, nil)

            let sql = "INSERT OR REPLACE INTO descargas (id_descarga, datos_json, creado_en) VALUES (?, ?, ?);"
            var sentencia: OpaquePointer?
            if sqlite3_prepare_v2(db, sql, -1, &sentencia, nil) == SQLITE_OK {
                let codificador = JSONEncoder()
                for elemento in descargas {
                    guard let datos = try? codificador.encode(elemento),
                          let json = String(data: datos, encoding: .utf8) else { continue }
                    sqlite3_reset(sentencia)
                    sqlite3_clear_bindings(sentencia)
                    sqlite3_bind_int64(sentencia, 1, elemento.idDescarga)
                    sqlite3_bind_text(sentencia, 2, json, -1, transitorioSQLite)
                    sqlite3_bind_int64(sentencia, 3, elemento.creadoEn)
                    sqlite3_step(sentencia)
                }
            }
            sqlite3_finalize(sentencia)
            sqlite3_exec(db, "COMMIT;", nil, nil, nil)
        }
    }

    /**
     * Obtiene todas las descargas registradas en SQLite ordenadas por fecha de creación descendente.
     *
     * @return Arreglo de ElementoDescarga persistidos.
     */
    func obtenerDescargas() -> [ElementoDescarga] {
        cola.sync {
            guard let db else { return [] }
            var lista: [ElementoDescarga] = []
            let sql = "SELECT datos_json FROM descargas ORDER BY creado_en DESC;"
            var sentencia: OpaquePointer?
            if sqlite3_prepare_v2(db, sql, -1, &sentencia, nil) == SQLITE_OK {
                let decodificador = JSONDecoder()
                while sqlite3_step(sentencia) == SQLITE_ROW {
                    if let cJson = sqlite3_column_text(sentencia, 0) {
                        let json = String(cString: cJson)
                        if let datos = json.data(using: .utf8),
                           let item = try? decodificador.decode(ElementoDescarga.self, from: datos) {
                            lista.append(item)
                        }
                    }
                }
            }
            sqlite3_finalize(sentencia)
            return lista
        }
    }

    /**
     * Registra un episodio concreto como visto para la cuenta indicada.
     *
     * @param idEpisodio Identificador canónico del episodio (por ejemplo, "1399_s1_e1").
     * @param idCuenta Identificador único de la cuenta propietaria.
     */
    func marcarEpisodioVisto(idEpisodio: String, idCuenta: String) {
        let ahora = Int64(Date().timeIntervalSince1970 * 1000)
        cola.sync {
            guard let db else { return }
            let sql = "INSERT OR REPLACE INTO episodios_vistos (id_cuenta, id_episodio, marcado_en) VALUES (?, ?, ?);"
            var sentencia: OpaquePointer?
            if sqlite3_prepare_v2(db, sql, -1, &sentencia, nil) == SQLITE_OK {
                sqlite3_bind_text(sentencia, 1, idCuenta, -1, transitorioSQLite)
                sqlite3_bind_text(sentencia, 2, idEpisodio, -1, transitorioSQLite)
                sqlite3_bind_int64(sentencia, 3, ahora)
                sqlite3_step(sentencia)
            }
            sqlite3_finalize(sentencia)
        }
    }

    /**
     * Retira la marca de visto de un episodio concreto para la cuenta indicada.
     *
     * @param idEpisodio Identificador canónico del episodio.
     * @param idCuenta Identificador único de la cuenta propietaria.
     */
    func desmarcarEpisodioVisto(idEpisodio: String, idCuenta: String) {
        cola.sync {
            guard let db else { return }
            let sql = "DELETE FROM episodios_vistos WHERE id_cuenta = ? AND id_episodio = ?;"
            var sentencia: OpaquePointer?
            if sqlite3_prepare_v2(db, sql, -1, &sentencia, nil) == SQLITE_OK {
                sqlite3_bind_text(sentencia, 1, idCuenta, -1, transitorioSQLite)
                sqlite3_bind_text(sentencia, 2, idEpisodio, -1, transitorioSQLite)
                sqlite3_step(sentencia)
            }
            sqlite3_finalize(sentencia)
        }
    }

    /**
     * Devuelve el conjunto completo de identificadores de episodios marcados como vistos por una cuenta.
     *
     * @param idCuenta Identificador único de la cuenta propietaria.
     * @return Conjunto Set de identificadores de episodios vistos.
     */
    func obtenerEpisodiosVistos(idCuenta: String) -> Set<String> {
        cola.sync {
            guard let db else { return [] }
            var vistos = Set<String>()
            let sql = "SELECT id_episodio FROM episodios_vistos WHERE id_cuenta = ?;"
            var sentencia: OpaquePointer?
            if sqlite3_prepare_v2(db, sql, -1, &sentencia, nil) == SQLITE_OK {
                sqlite3_bind_text(sentencia, 1, idCuenta, -1, transitorioSQLite)
                while sqlite3_step(sentencia) == SQLITE_ROW {
                    if let cId = sqlite3_column_text(sentencia, 0) {
                        vistos.insert(String(cString: cId))
                    }
                }
            }
            sqlite3_finalize(sentencia)
            return vistos
        }
    }
}
