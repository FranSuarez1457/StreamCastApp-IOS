import Foundation

/// Fuente de datos local encargada de persistir y migrar el catálogo de descargas offline mediante DaoDescargas.
final class FuenteDatosLocalDescargas {
    static let compartido = FuenteDatosLocalDescargas()

    private let dao: DaoDescargas
    private let preferencias = UserDefaults.standard
    private let claveDescargasHeredada = "streamcast_downloads_v1"

    /**
     * Inicializa la fuente de datos de descargas migrando automáticamente registros heredados desde UserDefaults hacia SQLite.
     *
     * @param dao Instancia DaoDescargas para acceso a SQLite.
     */
    init(dao: DaoDescargas = DaoDescargas()) {
        self.dao = dao
        migrarDescargasHeredadasSiExisten()
    }

    /**
     * Traslada descargas antiguas almacenadas en UserDefaults hacia SQLite una sola vez.
     */
    private func migrarDescargasHeredadasSiExisten() {
        guard let datos = preferencias.data(forKey: claveDescargasHeredada),
              let heredadas = try? JSONDecoder().decode([EntidadDescarga].self, from: datos) else {
            return
        }
        if dao.obtenerTodas().isEmpty && !heredadas.isEmpty {
            dao.guardarTodas(heredadas)
        }
        preferencias.removeObject(forKey: claveDescargasHeredada)
    }

    /**
     * Recupera el listado completo de descargas almacenadas en SQLite.
     *
     * @return Arreglo de EntidadDescarga persistidos.
     */
    func cargarDescargas() -> [EntidadDescarga] {
        dao.obtenerTodas()
    }

    /**
     * Guarda en SQLite la lista actualizada de descargas locales.
     *
     * @param elementos Arreglo actualizado de EntidadDescarga a persistir.
     */
    func guardarDescargas(_ elementos: [EntidadDescarga]) {
        dao.guardarTodas(elementos)
    }
}
