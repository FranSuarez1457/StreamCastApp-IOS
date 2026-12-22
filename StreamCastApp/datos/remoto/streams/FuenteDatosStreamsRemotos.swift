import Foundation

/// Fuente remota que consulta en paralelo complementos compatibles con Stremio y provee streams de demostración.
final class FuenteDatosStreamsRemotos {
    private let sesion: URLSession

    /**
     * Inicializa la fuente remota de streams con una sesión URLSession de timeouts cortos.
     *
     * @param sesion Instancia URLSession configurada.
     */
    init(sesion: URLSession) {
        self.sesion = sesion
    }

    /**
     * Devuelve un conjunto de streams públicos de prueba (HLS y MP4) usados como respaldo cuando no hay fuentes.
     *
     * @return Arreglo de OpcionStream de demostración listos para reproducir.
     */
    func obtenerStreamsDemo() -> [OpcionStream] {
        [
            OpcionStream(
                nombreServidor: "Stream HLS Demo (Big Buck Bunny)",
                descripcion: "Stream HLS adaptable de prueba (Mux)",
                calidad: "1080p",
                urlVideo: "https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8",
                nombreAddon: "Demo",
                etiquetaIdioma: "Inglés / V.O."
            ),
            OpcionStream(
                nombreServidor: "MP4 Directo Demo (For Bigger Blazes)",
                descripcion: "MP4 directo HD (Google Storage)",
                calidad: "720p",
                urlVideo: "https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4",
                nombreAddon: "Demo",
                etiquetaIdioma: "Inglés / V.O."
            ),
            OpcionStream(
                nombreServidor: "Stream HLS Demo (Sintel)",
                descripcion: "Corto animado en HLS",
                calidad: "1080p",
                urlVideo: "https://bitdash-a.akamaihd.net/content/sintel/hls/playlist.m3u8",
                nombreAddon: "Demo",
                etiquetaIdioma: "Inglés / V.O."
            )
        ]
    }

    /**
     * Ejecuta en paralelo todas las consultas construidas contra addons Stremio y agrega sus resultados.
     *
     * @param consultas Listado de ConsultaComplemento a consultar.
     * @return Arreglo combinado de OpcionStream devueltos por todos los addons.
     */
    func consultarComplementosEnParalelo(_ consultas: [ConsultaComplemento]) async -> [OpcionStream] {
        await withTaskGroup(of: [OpcionStream].self) { grupo in
            for consulta in consultas {
                grupo.addTask { [self] in
                    await self.consultarAddon(
                        nombreAddon: consulta.nombreAddon,
                        cadenaUrl: consulta.cadenaUrl,
                        esFuenteRd: consulta.esFuenteRd
                    )
                }
            }
            var todos: [OpcionStream] = []
            for await lote in grupo { todos.append(contentsOf: lote) }
            return todos
        }
    }

    /**
     * Consulta un endpoint individual de addon Stremio y parsea sus resultados en objetos OpcionStream.
     *
     * @param nombreAddon Nombre identificador del addon consultado.
     * @param cadenaUrl URL completa del recurso JSON de streams del addon.
     * @param esFuenteRd Indica si la consulta fue autenticada con clave de Real-Debrid.
     * @return Arreglo de OpcionStream extraídos del addon, o arreglo vacío si falla.
     */
    func consultarAddon(nombreAddon: String, cadenaUrl: String, esFuenteRd: Bool) async -> [OpcionStream] {
        guard let url = URL(string: cadenaUrl) else { return [] }
        do {
            let (datos, respuesta) = try await sesion.data(from: url)
            guard let http = respuesta as? HTTPURLResponse, (200..<300).contains(http.statusCode),
                  let json = try JSONSerialization.jsonObject(with: datos) as? [String: Any],
                  let streams = json["streams"] as? [[String: Any]] else {
                return []
            }

            return streams.compactMap { elemento -> OpcionStream? in
                let tituloCrudo = (elemento["title"] as? String) ?? (elemento["description"] as? String) ?? ""
                let nombreCrudo = (elemento["name"] as? String) ?? nombreAddon
                let urlDirecta = elemento["url"] as? String ?? ""
                let hashInfo = elemento["infoHash"] as? String ?? AnalizadorMetadatosStream.extraerHashInfo(desde: urlDirecta)

                let urlFinal = !urlDirecta.isEmpty ? urlDirecta : (hashInfo.isEmpty ? "" : "magnet:?xt=urn:btih:\(hashInfo)")
                guard !urlFinal.isEmpty else { return nil }

                let textoCombinado = "\(nombreCrudo) \(tituloCrudo)"
                let calidad = AnalizadorMetadatosStream.detectarCalidad(textoCombinado)
                let idioma = AnalizadorMetadatosStream.detectarIdioma(textoCombinado)
                let tamano = AnalizadorMetadatosStream.extraerTamanoArchivo(tituloCrudo)
                let esRd = esFuenteRd || textoCombinado.lowercased().contains("[rd") || textoCombinado.lowercased().contains("realdebrid")

                return OpcionStream(
                    nombreServidor: nombreCrudo.replacingOccurrences(of: "\n", with: " "),
                    descripcion: tituloCrudo.replacingOccurrences(of: "\n", with: " • "),
                    calidad: calidad,
                    urlVideo: urlFinal,
                    esRealDebrid: esRd,
                    nombreAddon: nombreAddon,
                    etiquetaIdioma: idioma,
                    tamanoArchivo: tamano,
                    hashInfo: hashInfo
                )
            }
        } catch {
            return []
        }
    }
}
