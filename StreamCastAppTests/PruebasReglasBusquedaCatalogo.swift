import XCTest
@testable import StreamCastApp

/// Pruebas unitarias de las reglas de filtrado de búsqueda, géneros por tipo y catálogo de colecciones editoriales.
final class PruebasReglasBusquedaCatalogo: XCTestCase {
    /**
     * Comprueba que el filtro por tipo separe correctamente películas, series y resultados mixtos ("Todo").
     */
    func testFiltrarPorTipoSeparaPeliculasYSeries() {
        let elementos = [
            ElementoMedia(id: "101", titulo: "Dune", tipo: "movie"),
            ElementoMedia(id: "202", titulo: "Breaking Bad", tipo: "serie"),
            ElementoMedia(id: "303", titulo: "Interstellar", tipo: "MOVIE"),
            ElementoMedia(id: "404", titulo: "Dark", tipo: "tv")
        ]

        let soloPeliculas = ReglasBusquedaCatalogo.filtrarPorTipo(elementos, tipoFiltro: "Películas")
        let soloSeries = ReglasBusquedaCatalogo.filtrarPorTipo(elementos, tipoFiltro: "Series")
        let todos = ReglasBusquedaCatalogo.filtrarPorTipo(elementos, tipoFiltro: "Todo")

        XCTAssertEqual(soloPeliculas.map(\.titulo), ["Dune", "Interstellar"])
        XCTAssertEqual(soloSeries.map(\.titulo), ["Breaking Bad", "Dark"])
        XCTAssertEqual(todos.count, 4)
    }

    /**
     * Verifica que las listas de géneros de películas y series incluyan la opción por defecto y géneros específicos de cada tipo.
     */
    func testOpcionesGeneroPorTipoDeCatalogo() {
        let generosPelicula = ReglasBusquedaCatalogo.opcionesGenero(esPelicula: true)
        let generosSerie = ReglasBusquedaCatalogo.opcionesGenero(esPelicula: false)

        XCTAssertEqual(generosPelicula.first, "Todos los géneros")
        XCTAssertEqual(generosSerie.first, "Todos los géneros")
        XCTAssertTrue(generosPelicula.contains("Ciencia Ficción"))
        XCTAssertTrue(generosSerie.contains("Acción y Aventura"))
        XCTAssertFalse(generosSerie.contains("Bélica"))
    }

    /**
     * Garantiza que todas las colecciones editoriales de Explorar tengan títulos únicos y categorías válidas.
     */
    func testColeccionesExplorarUnicasYCategoriasValidas() {
        let colecciones = ColeccionExplorar.todasLasColecciones
        let categoriasValidas = Set(ReglasBusquedaCatalogo.categoriasExplorar)
        let titulosUnicos = Set(colecciones.map(\.titulo))

        XCTAssertFalse(colecciones.isEmpty)
        XCTAssertEqual(titulosUnicos.count, colecciones.count)
        for coleccion in colecciones {
            XCTAssertTrue(categoriasValidas.contains(coleccion.categoria), "Categoría desconocida: \(coleccion.categoria)")
        }
    }
}
