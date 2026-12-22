import XCTest
@testable import StreamCastApp

/// Repositorio simulado para probar casos de uso sin depender de la red real de TMDB (respuesta válida y fallo controlado).
private final class RepositorioCatalogoSimulado: ProtocoloRepositorioCatalogo {
    var resultadosSimulados: [ElementoMedia] = []
    var errorSimulado: Error? = nil

    /**
     * Devuelve los resultados simulados configurados o lanza el error controlado en pruebas.
     *
     * @param consulta Texto buscado.
     * @param pagina Número de página.
     * @return Lista simulada de ElementoMedia.
     * @throws Error configurado en errorSimulado.
     */
    func buscarMulti(consulta: String, pagina: Int) async throws -> [ElementoMedia] {
        if let errorSimulado { throw errorSimulado }
        return resultadosSimulados.filter { $0.titulo.localizedCaseInsensitiveContains(consulta) }
    }

    /**
     * Devuelve el catálogo general simulado o lanza el error configurado.
     *
     * @param tipo Tipo de catálogo.
     * @param pagina Página solicitada.
     * @param orden Orden solicitado.
     * @param nombreGenero Género solicitado.
     * @param nombrePlataforma Plataforma solicitada.
     * @param nombreFestividad Festividad solicitada.
     * @return Lista simulada de ElementoMedia.
     * @throws Error configurado en errorSimulado.
     */
    func obtenerCatalogoGeneral(tipo: String, pagina: Int, orden: String, nombreGenero: String, nombrePlataforma: String, nombreFestividad: String) async throws -> [ElementoMedia] {
        if let errorSimulado { throw errorSimulado }
        return resultadosSimulados
    }
}

/// Pruebas unitarias de persistencia SQLite por cuenta (BaseDatosApp/DaoMedia) e inyección de repositorio simulado.
final class PruebasPersistenciaYMockCatalogo: XCTestCase {
    /**
     * Verifica que el caso de uso BuscarContenido funcione con un repositorio simulado tanto en éxito como en error de red.
     */
    func testBuscarContenidoConRepositorioSimuladoExitoYError() async throws {
        let mock = RepositorioCatalogoSimulado()
        mock.resultadosSimulados = [
            ElementoMedia(id: "1", titulo: "Dune: Parte Dos", tipo: "movie"),
            ElementoMedia(id: "2", titulo: "El Padrino", tipo: "movie")
        ]
        let casoDeUso = BuscarContenido(repositorio: mock)

        let encontrados = try await casoDeUso.ejecutar(consulta: "Dune", pagina: 1)
        XCTAssertEqual(encontrados.count, 1)
        XCTAssertEqual(encontrados.first?.titulo, "Dune: Parte Dos")

        mock.errorSimulado = URLError(.notConnectedToInternet)
        do {
            _ = try await casoDeUso.ejecutar(consulta: "Dune", pagina: 1)
            XCTFail("Debería propagar el error de red simulado")
        } catch let error as URLError {
            XCTAssertEqual(error.code, .notConnectedToInternet)
        }
    }

    /**
     * Comprueba el almacenamiento, aislamiento por cuenta y marcado de episodios vistos en SQLite3 (DaoMedia).
     */
    func testPersistenciaSQLiteAislamientoPorCuentaYEpisodiosVistos() {
        let dao = DaoMedia()
        let cuentaA = "test_cuenta_a_\(UUID().uuidString)"
        let cuentaB = "test_cuenta_b_\(UUID().uuidString)"
        defer {
            dao.limpiarCuenta(idCuenta: cuentaA)
            dao.limpiarCuenta(idCuenta: cuentaB)
            dao.desmarcarEpisodioVisto(idEpisodio: "1399_s1_e1", idCuenta: cuentaA)
        }

        let entidad = EntidadMedia(idMedio: "603", tipo: "movie", titulo: "Matrix", posicionActualMs: 420_000, duracionMs: 8_160_000)
        dao.guardar(entidad, idCuenta: cuentaA)

        let recuperadoA = dao.obtenerTodas(idCuenta: cuentaA)["603"]
        let recuperadoB = dao.obtenerTodas(idCuenta: cuentaB)["603"]

        XCTAssertEqual(recuperadoA?.titulo, "Matrix")
        XCTAssertEqual(recuperadoA?.posicionActualMs, 420_000)
        XCTAssertNil(recuperadoB, "Los datos locales de una cuenta no deben filtrarse a otra cuenta")

        dao.marcarEpisodioVisto(idEpisodio: "1399_s1_e1", idCuenta: cuentaA)
        XCTAssertTrue(dao.obtenerEpisodiosVistos(idCuenta: cuentaA).contains("1399_s1_e1"))
        XCTAssertFalse(dao.obtenerEpisodiosVistos(idCuenta: cuentaB).contains("1399_s1_e1"))

        dao.desmarcarEpisodioVisto(idEpisodio: "1399_s1_e1", idCuenta: cuentaA)
        XCTAssertFalse(dao.obtenerEpisodiosVistos(idCuenta: cuentaA).contains("1399_s1_e1"))
    }

    /**
     * Comprueba que sin permiso de almacenamiento multimedia concedido en iOS no se consulta el espacio libre ni se permiten descargas.
     */
    @MainActor
    func testPermisoAlmacenamientoBloqueaEspacioYDescargasSinConsentimiento() {
        let gestorPermiso = GestorPermisoAlmacenamiento.compartido
        defer {
            gestorPermiso.restablecerParaPruebas()
        }

        gestorPermiso.denegarParaPruebas()
        XCTAssertFalse(gestorPermiso.estaConcedido)
        XCTAssertTrue(gestorPermiso.estaDenegadoEnSistema)
        XCTAssertNil(RepositorioDescargas.compartido.bytesDisponiblesAlmacenamiento())

        let resultado = RepositorioDescargas.compartido.iniciarDescarga(
            idMedio: "test_permiso_almacenamiento",
            titulo: "Prueba",
            subtexto: "1080p",
            urlPoster: nil,
            urlVideo: "https://example.com/video.mp4"
        )
        if case .success = resultado {
            XCTFail("No debería permitirse iniciar una descarga cuando el permiso de almacenamiento está denegado")
        }

        gestorPermiso.concederParaPruebas()
        XCTAssertTrue(gestorPermiso.estaConcedido)
        XCTAssertFalse(gestorPermiso.estaDenegadoEnSistema)
        XCTAssertNotNil(RepositorioDescargas.compartido.bytesDisponiblesAlmacenamiento())
    }

    /**
     * Comprueba que sin permiso de red local concedido en iOS no se inicia el descubrimiento Google Cast.
     */
    @MainActor
    func testPermisoRedLocalBloqueaBusquedaCastSinConsentimiento() {
        let gestorPermiso = GestorPermisoRedLocal.compartido
        defer {
            GestorCast.compartido.detenerBusqueda()
            gestorPermiso.restablecerParaPruebas()
        }

        gestorPermiso.denegarParaPruebas()
        XCTAssertFalse(gestorPermiso.estaConcedido)
        XCTAssertTrue(gestorPermiso.estaDenegadoEnSistema)

        GestorCast.compartido.iniciarBusqueda()
        XCTAssertFalse(GestorCast.compartido.estaBuscando, "No debe iniciarse la búsqueda Cast sin permiso de red local")

        gestorPermiso.concederParaPruebas()
        XCTAssertTrue(gestorPermiso.estaConcedido)
        XCTAssertFalse(gestorPermiso.estaDenegadoEnSistema)
    }
}
