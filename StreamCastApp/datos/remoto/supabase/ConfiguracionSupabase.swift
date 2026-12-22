import Foundation

/// Utilidades puras para codificar filtros PostgREST, generar variantes de enlaces `tmdb://` y parsear filas a ElementoMultimedia.
typealias AyudanteConsultasSupabase = ConfiguracionSupabase
enum ConfiguracionSupabase {
    /**
     * Codifica un valor de filtro para consultas PostgREST escapando caracteres reservados de URL y operadores.
     *
     * @param valor Cadena sin codificar (UUID, media_id, enlace o título).
     * @return Cadena segura con percent-encoding UTF-8.
     */
    static func codificarValorConsulta(_ valor: String) -> String {
        var permitidos = CharacterSet.urlQueryAllowed
        permitidos.remove(charactersIn: "&=+#/?,()")
        return valor.addingPercentEncoding(withAllowedCharacters: permitidos) ?? valor
    }

    /**
     * Envuelve y escapa un valor entre comillas dobles para operadores PostgREST `in.(...)` y `or=(...)`.
     *
     * @param valor Cadena original a entrecomillar.
     * @return Cadena escapada y codificada para insertarse en la URL de PostgREST.
     */
    static func entrecomillarCodificadoPostgrest(_ valor: String) -> String {
        let escapado = valor
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        return codificarValorConsulta("\"\(escapado)\"")
    }

    /**
     * Genera todas las variantes de clave válidas en Supabase para un mismo título (ID numérico y URIs `tmdb://...`).
     *
     * @param idCrudo Identificador o enlace recibido (por ejemplo, "81188" o "tmdb://movie/81188").
     * @param esSerie Tipo opcional para restringir la URI a película o serie (nil incluye ambas variantes).
     * @return Lista sin duplicados de claves candidatas.
     */
    static func variantesDeEnlace(para idCrudo: String, esSerie: Bool? = nil) -> [String] {
        var candidatas: [String] = []
        let limpio = idCrudo.trimmingCharacters(in: .whitespacesAndNewlines)
        if !limpio.isEmpty { candidatas.append(limpio) }

        if let tid = ElementoMultimedia.extraerIdTmdb(desde: limpio) {
            let numerico = "\(tid)"
            if !candidatas.contains(numerico) { candidatas.append(numerico) }
            if esSerie != true {
                let uriPelicula = "tmdb://movie/\(tid)"
                if !candidatas.contains(uriPelicula) { candidatas.append(uriPelicula) }
            }
            if esSerie != false {
                for uri in ["tmdb://tv/\(tid)", "tmdb://serie/\(tid)", "tmdb://series/\(tid)"] where !candidatas.contains(uri) {
                    candidatas.append(uri)
                }
            }
        }
        return candidatas
    }

    /**
     * Construye el valor canónico de `link` para nuevas inserciones en `watched` y `favorites`.
     *
     * @param elemento Elemento ElementoMultimedia a persistir.
     * @return Cadena `link` normalizada y no vacía.
     */
    static func enlaceCanonico(para elemento: ElementoMultimedia) -> String {
        if let enlaceExistente = elemento.enlace?.trimmingCharacters(in: .whitespacesAndNewlines),
           enlaceExistente.lowercased().hasPrefix("tmdb://") {
            return enlaceExistente
        }
        if let tid = elemento.idTmdb {
            return elemento.esSerie ? "tmdb://tv/\(tid)" : "tmdb://movie/\(tid)"
        }
        return elemento.claveRemota
    }

    /**
     * Extrae una representación de texto no vacía a partir de un valor JSON que puede ser String o NSNumber.
     *
     * @param valor Valor crudo proveniente de un diccionario JSON deserializado.
     * @return Cadena recortada si tiene contenido, o nil en caso contrario.
     */
    static func textoNoVacio(_ valor: Any?) -> String? {
        if let texto = valor as? String {
            let limpio = texto.trimmingCharacters(in: .whitespacesAndNewlines)
            return limpio.isEmpty ? nil : limpio
        }
        if let numero = valor as? NSNumber {
            return numero.stringValue
        }
        return nil
    }

    /**
     * Transforma un arreglo de filas PostgREST (favorites, watched o list_items) en ElementoMultimedia deduplicados.
     * Nunca usa el PK numérico interno `id` de Supabase como ID de TMDB para evitar redirecciones erróneas.
     *
     * @param filas Filas JSON devueltas por Supabase.
     * @return Arreglo limpio y deduplicado de ElementoMultimedia.
     */
    static func parsearElementosMultimedia(desde filas: [[String: Any]]) -> [ElementoMultimedia] {
        var resultado: [ElementoMultimedia] = []
        var vistos = Set<String>()

        for (indice, fila) in filas.enumerated() {
            let valorIdMedio = textoNoVacio(fila["media_id"])
            let valorEnlace = textoNoVacio(fila["link"])
            let valorTitulo = textoNoVacio(fila["title"]) ?? "Contenido"
            let tipoCrudo = textoNoVacio(fila["media_type"]) ?? "movie"
            let inferidoPorEnlace: String? = {
                let enlaceMinus = (valorEnlace ?? valorIdMedio ?? "").lowercased()
                if enlaceMinus.hasPrefix("tmdb://tv/") || enlaceMinus.hasPrefix("tmdb://serie") {
                    return "serie"
                }
                return nil
            }()
            let tipoNormalizado = ElementoMultimedia.normalizarTipoMedio(inferidoPorEnlace ?? tipoCrudo)
            let valorPoster = ElementoMultimedia.normalizarUrlPoster(textoNoVacio(fila["poster_url"]))
            let valorNota = textoNoVacio(fila["rating"])
            let plataformaCruda = textoNoVacio(fila["platform"])
            let valorPlataforma = (plataformaCruda?.uppercased() == "EMPTY") ? nil : plataformaCruda

            let idResuelto: String
            if let valorIdMedio {
                idResuelto = valorIdMedio
            } else if let valorEnlace {
                idResuelto = valorEnlace
            } else if let pk = textoNoVacio(fila["id"]) {
                idResuelto = "row_\(pk)"
            } else {
                idResuelto = "title:\(valorTitulo)_\(indice)"
            }

            let elemento = ElementoMultimedia(
                id: idResuelto,
                titulo: valorTitulo,
                tipo: tipoNormalizado,
                urlPoster: valorPoster,
                urlFondo: valorPoster,
                valoracion: valorNota,
                informacion: tipoNormalizado == "serie" ? "Serie" : "Película",
                enlace: valorEnlace ?? valorIdMedio,
                plataforma: valorPlataforma
            )

            if vistos.insert(elemento.claveIdentidadUnica).inserted {
                resultado.append(elemento)
            }
        }
        return resultado
    }
}
