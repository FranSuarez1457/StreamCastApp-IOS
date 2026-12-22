import Foundation

/// Gestor dedicado a validar la caducidad de tokens JWT y coordinar renovaciones deduplicadas mediante refresh_token.
@MainActor
final class GestorTokenJwt {
    private let almacen: AlmacenSesion
    private let alRevocarSesion: () -> Void
    private var tareaRefrescoActiva: Task<String?, Never>? = nil

    /**
     * Crea el gestor JWT enlazado al almacén cifrado de sesión y al callback ante sesión revocada.
     *
     * @param almacen Almacén cifrado AlmacenSesion.
     * @param alRevocarSesion Callback ejecutado si el servidor rechaza definitivamente el refresh_token.
     */
    init(almacen: AlmacenSesion, alRevocarSesion: @escaping () -> Void) {
        self.almacen = almacen
        self.alRevocarSesion = alRevocarSesion
    }

    /**
     * Cancela cualquier tarea de renovación de token en curso (usado al cerrar sesión).
     */
    func cancelarRefrescoPendiente() {
        tareaRefrescoActiva?.cancel()
        tareaRefrescoActiva = nil
    }

    /**
     * Decodifica el claim `exp` (segundos Unix) de un JWT para detectar expiración antes de enviar peticiones.
     *
     * @param jwt Cadena JWT en formato header.payload.signature.
     * @return Marca temporal Unix en segundos de expiración, o nil si no puede decodificarse.
     */
    func extraerExpiracionJwt(_ jwt: String) -> TimeInterval? {
        let segmentos = jwt.split(separator: ".")
        guard segmentos.count >= 2 else { return nil }
        var base64 = String(segmentos[1])
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let resto = base64.count % 4
        if resto > 0 { base64 += String(repeating: "=", count: 4 - resto) }
        guard let datos = Data(base64Encoded: base64),
              let json = try? JSONSerialization.jsonObject(with: datos) as? [String: Any],
              let exp = json["exp"] as? TimeInterval else {
            return nil
        }
        return exp
    }

    /**
     * Devuelve un token JWT vigente, renovándolo automáticamente si falta menos de 60 segundos para caducar.
     *
     * @param forzarRefresco Si es true fuerza la renovación inmediata contra Supabase Auth.
     * @param ejecutorRefresco Bloque asíncrono que ejecuta la llamada HTTP de renovación usando el refresh_token.
     * @return Token JWT válido o nil si no existe sesión o no se pudo renovar.
     */
    func asegurarTokenValido(
        forzarRefresco: Bool = false,
        ejecutorRefresco: @escaping (String) async throws -> (Any, HTTPURLResponse)
    ) async -> String? {
        guard let uid = almacen.idUsuario, !uid.isEmpty else { return nil }

        if !forzarRefresco, let token = almacen.tokenAcceso, !token.isEmpty {
            var exp = almacen.expiraEn
            if exp <= 0, let decodificado = extraerExpiracionJwt(token) {
                exp = decodificado
                almacen.expiraEn = decodificado
            }
            if exp <= 0 || exp > Date().timeIntervalSince1970 + 60 {
                return token
            }
        }
        return await refrescarTokenSesion(ejecutorRefresco: ejecutorRefresco)
    }

    /**
     * Renueva la sesión en Supabase Auth mediante `grant_type=refresh_token` deduplicando llamadas concurrentes.
     *
     * @param ejecutorRefresco Bloque HTTP que realiza el POST de renovación.
     * @return Nuevo access_token JWT si tuvo éxito, o nil si falló.
     */
    private func refrescarTokenSesion(
        ejecutorRefresco: @escaping (String) async throws -> (Any, HTTPURLResponse)
    ) async -> String? {
        if let existente = tareaRefrescoActiva {
            return await existente.value
        }

        let tarea = Task<String?, Never> { [weak self] in
            guard let self, let refrescoGuardado = self.almacen.tokenRefresco, !refrescoGuardado.isEmpty else {
                return nil
            }
            do {
                let (objeto, respuesta) = try await ejecutorRefresco(refrescoGuardado)
                if (200..<300).contains(respuesta.statusCode),
                   let dict = objeto as? [String: Any],
                   let nuevoAcceso = dict["access_token"] as? String,
                   !nuevoAcceso.isEmpty {
                    let nuevoRefresco = (dict["refresh_token"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? refrescoGuardado
                    let expiraEnSegundos = (dict["expires_in"] as? NSNumber)?.doubleValue ?? 3600
                    self.almacen.actualizarTokens(
                        tokenAcceso: nuevoAcceso,
                        tokenRefresco: nuevoRefresco,
                        expiraEn: Date().timeIntervalSince1970 + expiraEnSegundos
                    )
                    return nuevoAcceso
                }

                if respuesta.statusCode == 400 || respuesta.statusCode == 401 {
                    print("[Supabase] Refresh token rechazado (HTTP \(respuesta.statusCode)); cerrando sesión.")
                    self.alRevocarSesion()
                }
            } catch {
                print("[Supabase] Error de red al renovar token: \(error.localizedDescription)")
            }
            return nil
        }

        tareaRefrescoActiva = tarea
        let resultado = await tarea.value
        tareaRefrescoActiva = nil
        return resultado
    }
}
