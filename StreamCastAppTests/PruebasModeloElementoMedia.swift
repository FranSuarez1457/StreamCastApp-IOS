import XCTest
@testable import StreamCastApp

/// Pruebas unitarias de normalización de identidad, extracción segura de IDs TMDB, progreso y reglas de seguimiento.
final class PruebasModeloElementoMedia: XCTestCase {
    /**
     * Comprueba la normalización de tipos de medio y la extracción segura de IDs TMDB evitando falsos positivos.
     */
    func testNormalizacionYExtraccionIdTmdb() {
        XCTAssertEqual(ElementoMedia.normalizarTipoMedio("TV"), "serie")
        XCTAssertEqual(ElementoMedia.normalizarTipoMedio("series"), "serie")
        XCTAssertEqual(ElementoMedia.normalizarTipoMedio("MOVIE"), "movie")

        XCTAssertEqual(ElementoMedia.extraerIdTmdb(desde: "81188"), 81188)
        XCTAssertEqual(ElementoMedia.extraerIdTmdb(desde: "tmdb://movie/81188"), 81188)
        XCTAssertEqual(ElementoMedia.extraerIdTmdb(desde: "1399_s1_e2"), 1399)
        XCTAssertNil(ElementoMedia.extraerIdTmdb(desde: "row_12345"))
        XCTAssertNil(ElementoMedia.extraerIdTmdb(desde: "tt0944947"))
    }

    /**
     * Verifica que dos representaciones del mismo título (ID numérico y URI tmdb://) coincidan sin colisionar entre película y serie.
     */
    func testIdentidadYCoincidenciaSinColisiones() {
        let peliA = ElementoMedia(id: "81188", titulo: "Peli", tipo: "movie")
        let peliB = ElementoMedia(id: "tmdb://movie/81188", titulo: "Peli", tipo: "MOVIE")
        let serieMismoId = ElementoMedia(id: "81188", titulo: "Serie", tipo: "serie")

        XCTAssertEqual(peliA.claveIdentidadUnica, peliB.claveIdentidadUnica)
        XCTAssertTrue(peliA.coincideCon(peliB))
        XCTAssertFalse(peliA.coincideCon(serieMismoId))
        XCTAssertNotEqual(peliA.claveIdentidadUnica, serieMismoId.claveIdentidadUnica)
    }

    /**
     * Comprueba el cálculo acotado del progreso de reproducción y la normalización de URLs relativas de póster.
     */
    func testProgresoEntidadYNormalizacionPoster() {
        let entidad = EntidadMedia(idMedio: "550", posicionActualMs: 1_800_000, duracionMs: 3_600_000)
        XCTAssertEqual(entidad.fraccionProgreso, 0.5, accuracy: 0.001)

        let entidadCero = EntidadMedia(idMedio: "551", posicionActualMs: 10_000, duracionMs: 0)
        XCTAssertEqual(entidadCero.fraccionProgreso, 0.0)

        let url = ElementoMedia.normalizarUrlPoster("/abc123.jpg")
        XCTAssertEqual(url, "\(Constantes.urlBaseImagenTmdb)/abc123.jpg")
    }
}
