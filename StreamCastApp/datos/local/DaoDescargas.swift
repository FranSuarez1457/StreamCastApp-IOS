import Foundation

/// Objeto de acceso a datos (DAO) dedicado a las operaciones CRUD de la tabla descargas en BaseDatosApp.
final class DaoDescargas {
    private let baseDatos: BaseDatosApp

    /**
     * Inicializa el DAO de descargas inyectando la instancia de base de datos SQLite3.
     *
     * @param baseDatos Instancia BaseDatosApp compartida.
     */
    init(baseDatos: BaseDatosApp = .compartido) {
        self.baseDatos = baseDatos
    }

    /**
     * Recupera todas las descargas registradas en SQLite ordenadas por fecha de creación descendente.
     *
     * @return Arreglo de EntidadDescarga persistidos.
     */
    func obtenerTodas() -> [EntidadDescarga] {
        baseDatos.obtenerDescargas()
    }

    /**
     * Reemplaza de forma atómica el conjunto de registros de descargas en SQLite.
     *
     * @param descargas Arreglo actualizado de EntidadDescarga a guardar.
     */
    func guardarTodas(_ descargas: [EntidadDescarga]) {
        baseDatos.reemplazarDescargas(descargas)
    }
}
