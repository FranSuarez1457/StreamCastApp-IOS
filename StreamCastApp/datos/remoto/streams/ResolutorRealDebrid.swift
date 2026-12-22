import Foundation

/// Resolutor dedicado a convertir enlaces magnet/hashInfo en URLs HTTPS directas mediante la API REST de Real-Debrid.
final class ResolutorRealDebrid {
    private let sesion: URLSession

    /**
     * Inicializa el resolutor de Real-Debrid con la sesión HTTP compartida.
     *
     * @param sesion Instancia URLSession configurada con timeouts adecuados.
     */
    init(sesion: URLSession) {
        self.sesion = sesion
    }

    /**
     * Resuelve un enlace magnet/hashInfo en 4 pasos (addMagnet, selectFiles, info y unrestrict/link) hasta obtener una URL directa.
     *
     * @param hashInfo Hash BTIH del torrent a resolver.
     * @param claveApi Token Bearer personal de Real-Debrid del usuario.
     * @return URL HTTPS directa lista para reproducción o descarga.
     * @throws NSError si falta la API Key, el torrent no está cacheado o falla algún paso de la API.
     */
    func resolverTorrent(hashInfo: String, claveApi: String) async throws -> String {
        let claveLimpia = claveApi.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !claveLimpia.isEmpty else {
            throw NSError(domain: "RealDebrid", code: 401, userInfo: [NSLocalizedDescriptionKey: GestorIdioma.textoSincrono("Configura tu API Key de Real-Debrid en el Perfil.")])
        }

        // 1. addMagnet
        let magnet = "magnet:?xt=urn:btih:\(hashInfo)"
        var peticionAgregar = URLRequest(url: URL(string: "https://api.real-debrid.com/rest/1.0/torrents/addMagnet")!)
        peticionAgregar.httpMethod = "POST"
        peticionAgregar.setValue("Bearer \(claveLimpia)", forHTTPHeaderField: "Authorization")
        peticionAgregar.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        peticionAgregar.httpBody = "magnet=\(codificarFormularioURL(magnet))".data(using: .utf8)

        let (datosAgregar, _) = try await sesion.data(for: peticionAgregar)
        guard let jsonAgregar = try JSONSerialization.jsonObject(with: datosAgregar) as? [String: Any],
              let idTorrent = jsonAgregar["id"] as? String else {
            throw NSError(domain: "RealDebrid", code: 500, userInfo: [NSLocalizedDescriptionKey: GestorIdioma.textoSincrono("Error añadiendo magnet a Real-Debrid.")])
        }

        // 2. selectFiles
        var peticionArchivos = URLRequest(url: URL(string: "https://api.real-debrid.com/rest/1.0/torrents/selectFiles/\(idTorrent)")!)
        peticionArchivos.httpMethod = "POST"
        peticionArchivos.setValue("Bearer \(claveLimpia)", forHTTPHeaderField: "Authorization")
        peticionArchivos.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        peticionArchivos.httpBody = "files=all".data(using: .utf8)
        _ = try await sesion.data(for: peticionArchivos)

        // 3. info
        var peticionInfo = URLRequest(url: URL(string: "https://api.real-debrid.com/rest/1.0/torrents/info/\(idTorrent)")!)
        peticionInfo.setValue("Bearer \(claveLimpia)", forHTTPHeaderField: "Authorization")
        let (datosInfo, _) = try await sesion.data(for: peticionInfo)
        guard let jsonInfo = try JSONSerialization.jsonObject(with: datosInfo) as? [String: Any],
              let enlaces = jsonInfo["links"] as? [String],
              let primerEnlace = enlaces.first else {
            throw NSError(domain: "RealDebrid", code: 404, userInfo: [NSLocalizedDescriptionKey: GestorIdioma.textoSincrono("El torrent no está cacheado en Real-Debrid.")])
        }

        // 4. unrestrict/link
        var peticionDesrestringir = URLRequest(url: URL(string: "https://api.real-debrid.com/rest/1.0/unrestrict/link")!)
        peticionDesrestringir.httpMethod = "POST"
        peticionDesrestringir.setValue("Bearer \(claveLimpia)", forHTTPHeaderField: "Authorization")
        peticionDesrestringir.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        peticionDesrestringir.httpBody = "link=\(codificarFormularioURL(primerEnlace))".data(using: .utf8)

        let (datosDesrestringir, _) = try await sesion.data(for: peticionDesrestringir)
        guard let jsonDesrestringir = try JSONSerialization.jsonObject(with: datosDesrestringir) as? [String: Any],
              let urlDescarga = jsonDesrestringir["download"] as? String else {
            throw NSError(domain: "RealDebrid", code: 500, userInfo: [NSLocalizedDescriptionKey: GestorIdioma.textoSincrono("No se pudo obtener enlace directo.")])
        }

        return urlDescarga
    }

    /**
     * Codifica de forma estricta un valor para cuerpos `application/x-www-form-urlencoded` escapando caracteres reservados RFC 3986.
     *
     * @param valor Cadena original a codificar (por ejemplo, un enlace magnet o URL con parámetros).
     * @return Cadena segura con percent-encoding RFC 3986.
     */
    private func codificarFormularioURL(_ valor: String) -> String {
        var permitidos = CharacterSet.alphanumerics
        permitidos.insert(charactersIn: "-._~")
        return valor.addingPercentEncoding(withAllowedCharacters: permitidos) ?? valor
    }
}
