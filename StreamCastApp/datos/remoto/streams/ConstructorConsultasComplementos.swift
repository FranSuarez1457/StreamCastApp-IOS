import Foundation

/// Representa una petición individual hacia un complemento compatible con el protocolo Stremio.
struct ConsultaComplemento {
    let nombreAddon: String
    let cadenaUrl: String
    let esFuenteRd: Bool
}

/// Constructor de URLs de consulta para los complementos Stremio (Peerflix, Torrentio, Comet y MediaFusion).
enum ConstructorConsultasComplementos {
    /**
     * Construye el listado de endpoints de addons Stremio a consultar para una película o episodio concreto.
     *
     * @param idImdb Identificador IMDb ("tt...") del título.
     * @param esSerie Indica si el contenido es una serie (true) o película (false).
     * @param temporada Número de temporada (solo para series).
     * @param episodio Número de episodio (solo para series).
     * @param claveRealDebrid Token personal opcional de Real-Debrid para añadir endpoints RD+.
     * @return Arreglo de ConsultaComplemento listo para ejecutarse en paralelo.
     */
    static func construir(
        idImdb: String,
        esSerie: Bool,
        temporada: Int,
        episodio: Int,
        claveRealDebrid: String?
    ) -> [ConsultaComplemento] {
        let segmentoMedio = esSerie ? "series/\(idImdb):\(temporada):\(episodio).json" : "movie/\(idImdb).json"
        let claveRd = claveRealDebrid?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        var consultas: [ConsultaComplemento] = []
        if !claveRd.isEmpty {
            consultas.append(ConsultaComplemento(
                nombreAddon: "Peerflix",
                cadenaUrl: "https://addon.peerflix.mov/language=es%7Crealdebrid=\(claveRd)/stream/\(segmentoMedio)",
                esFuenteRd: true
            ))
            consultas.append(ConsultaComplemento(
                nombreAddon: "Torrentio",
                cadenaUrl: "https://torrentio.strem.fun/sort=qualitysize%7Clanguage=spanish%7Crealdebrid=\(claveRd)/stream/\(segmentoMedio)",
                esFuenteRd: true
            ))
        }
        consultas.append(ConsultaComplemento(nombreAddon: "Peerflix", cadenaUrl: "https://addon.peerflix.mov/stream/\(segmentoMedio)", esFuenteRd: false))
        consultas.append(ConsultaComplemento(nombreAddon: "Torrentio", cadenaUrl: "https://torrentio.strem.fun/sort=qualitysize%7Clanguage=spanish/stream/\(segmentoMedio)", esFuenteRd: false))
        consultas.append(ConsultaComplemento(nombreAddon: "Comet", cadenaUrl: "https://comet.elfhosted.com/stream/\(segmentoMedio)", esFuenteRd: false))
        consultas.append(ConsultaComplemento(nombreAddon: "MediaFusion", cadenaUrl: "https://mediafusion.elfhosted.com/stream/\(segmentoMedio)", esFuenteRd: false))
        return consultas
    }
}
