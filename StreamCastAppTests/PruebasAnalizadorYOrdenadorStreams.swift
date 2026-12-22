import XCTest
@testable import StreamCastApp

/// Pruebas unitarias de detección de metadatos de streams (calidad, idioma, tamaño, hashInfo) y algoritmo de puntuación.
final class PruebasAnalizadorYOrdenadorStreams: XCTestCase {
    /**
     * Comprueba la extracción de infoHash BTIH, calidad con rango dinámico, idioma y tamaño de archivo.
     */
    func testExtraccionMetadatosStream() {
        let magnet = "magnet:?xt=urn:btih:ABCDEF1234567890&dn=Dune.2160p"
        XCTAssertEqual(AnalizadorMetadatosStream.extraerHashInfo(desde: magnet), "abcdef1234567890")
        XCTAssertEqual(AnalizadorMetadatosStream.extraerHashInfo(desde: "https://ejemplo.com/video.mp4"), "")

        XCTAssertEqual(AnalizadorMetadatosStream.detectarCalidad("Dune 2160p Dolby Vision"), "4K DV")
        XCTAssertEqual(AnalizadorMetadatosStream.detectarCalidad("Pelicula 1080p HDR10"), "1080p HDR")
        XCTAssertEqual(AnalizadorMetadatosStream.detectarCalidad("Episodio 720p"), "720p")

        XCTAssertEqual(AnalizadorMetadatosStream.detectarIdioma("Castellano + English 🇪🇸🇬🇧"), "Dual (ESP / ENG)")
        XCTAssertEqual(AnalizadorMetadatosStream.detectarIdioma("Audio Español 🇪🇸"), "Castellano")
        XCTAssertEqual(AnalizadorMetadatosStream.detectarIdioma("Audio Latino 🇲🇽"), "Latino")
        XCTAssertEqual(AnalizadorMetadatosStream.detectarIdioma("VOSE subtitulado"), "VOSE (Subtitulado)")
        XCTAssertEqual(AnalizadorMetadatosStream.detectarIdioma("English Original"), "Inglés / V.O.")

        XCTAssertEqual(AnalizadorMetadatosStream.extraerTamanoArchivo("Peerflix • 14.8 GB • 120 seeds"), "14.8 GB")
        XCTAssertEqual(AnalizadorMetadatosStream.extraerTamanoArchivo("Sin tamaño"), "")
    }

    /**
     * Verifica que el ordenador priorice Servidor Propio > Real-Debrid Castellano 4K > Torrentio Inglés 720p.
     */
    func testOrdenadorStreamsPriorizaMejoresFuentes() {
        let fuenteBasica = OpcionStream(
            nombreServidor: "Torrentio 720p",
            descripcion: "",
            calidad: "720p",
            urlVideo: "https://ejemplo.com/low.mp4",
            esRealDebrid: false,
            nombreAddon: "Torrentio",
            etiquetaIdioma: "Inglés / V.O."
        )
        let fuenteRealDebridEs = OpcionStream(
            nombreServidor: "Peerflix RD+ 4K",
            descripcion: "",
            calidad: "4K HDR",
            urlVideo: "https://ejemplo.com/rd4k.mp4",
            esRealDebrid: true,
            nombreAddon: "Peerflix",
            etiquetaIdioma: "Castellano"
        )
        let fuentePropia = OpcionStream(
            nombreServidor: "Servidor Privado",
            descripcion: "",
            calidad: "1080p",
            urlVideo: "https://ejemplo.com/privado.m3u8",
            esRealDebrid: false,
            nombreAddon: "Servidor Propio",
            etiquetaIdioma: "Castellano"
        )

        let ordenadas = OrdenadorStreams.ordenar([fuenteBasica, fuenteRealDebridEs, fuentePropia])
        XCTAssertEqual(ordenadas.map(\.nombreServidor), ["Servidor Privado", "Peerflix RD+ 4K", "Torrentio 720p"])
    }
}
