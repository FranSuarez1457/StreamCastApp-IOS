import Foundation

/// Fuente remota dedicada a la autenticación (inicio de sesión, registro) y sincronización del perfil de usuario en Supabase.
@MainActor
final class FuenteDatosAutenticacionSupabase {
    private let http: EjecutorHttpSupabase
    private let almacen: AlmacenSesion

    /**
     * Inicializa la fuente de autenticación con el ejecutor HTTP y el almacén de sesión cifrado.
     *
     * @param http Ejecutor HTTP EjecutorHttpSupabase.
     * @param almacen Almacén local AlmacenSesion.
     */
    init(http: EjecutorHttpSupabase, almacen: AlmacenSesion) {
        self.http = http
        self.almacen = almacen
    }

    /**
     * Inicia sesión mediante correo y contraseña en Supabase Auth y guarda la sesión resultante en Keychain.
     *
     * @param correo Correo electrónico de la cuenta.
     * @param contrasena Contraseña del usuario.
     * @return Perfil PerfilUsuario autenticado.
     * @throws NSError si las credenciales son incorrectas o falla la comunicación.
     */
    func iniciarSesion(correo: String, contrasena: String) async throws -> PerfilUsuario {
        let correoLimpio = correo.trimmingCharacters(in: .whitespacesAndNewlines)
        let peticion = try http.crearPeticion(
            ruta: "/auth/v1/token?grant_type=password",
            metodo: "POST",
            cuerpo: ["email": correoLimpio, "password": contrasena],
            usarTokenUsuario: false
        )
        let (objeto, resp) = try await http.ejecutarJSON(peticion)
        guard let dict = objeto as? [String: Any] else { throw URLError(.cannotParseResponse) }
        guard (200..<300).contains(resp.statusCode) else {
            let mensaje = (dict["error_description"] as? String) ?? (dict["msg"] as? String) ?? GestorIdioma.compartido.texto("Credenciales incorrectas")
            throw NSError(domain: "SupabaseAuth", code: resp.statusCode, userInfo: [NSLocalizedDescriptionKey: mensaje])
        }

        let acceso = dict["access_token"] as? String ?? ""
        let refresco = dict["refresh_token"] as? String ?? ""
        let expiraEnSeg = (dict["expires_in"] as? NSNumber)?.doubleValue ?? 3600
        let usuarioDict = dict["user"] as? [String: Any] ?? [:]
        let uid = usuarioDict["id"] as? String ?? ""
        let metadatos = usuarioDict["user_metadata"] as? [String: Any] ?? [:]
        let nombreCompleto = metadatos["full_name"] as? String ?? metadatos["name"] as? String ?? correoLimpio
        let alias = metadatos["username"] as? String ?? correoLimpio.components(separatedBy: "@").first ?? "usuario"

        let perfil = PerfilUsuario(id: uid, nombre: nombreCompleto, nombreUsuario: alias, correo: correoLimpio)
        almacen.guardarSesion(
            tokenAcceso: acceso,
            tokenRefresco: refresco,
            expiraEn: Date().timeIntervalSince1970 + expiraEnSeg,
            perfil: perfil
        )
        return perfil
    }

    /**
     * Registra un nuevo usuario comprobando primero la disponibilidad del alias y creando su fila en profiles.
     *
     * @param correo Correo electrónico de registro.
     * @param contrasena Contraseña elegida.
     * @param nombreCompleto Nombre completo visible del usuario.
     * @param nombreUsuario Alias único (se normaliza a minúsculas).
     * @return Perfil PerfilUsuario recién creado y autenticado.
     * @throws NSError (código 409) si el alias ya está ocupado o si falla el registro.
     */
    func registrarse(correo: String, contrasena: String, nombreCompleto: String, nombreUsuario: String) async throws -> PerfilUsuario {
        let correoLimpio = correo.trimmingCharacters(in: .whitespacesAndNewlines)
        let aliasLimpio = nombreUsuario.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        let peticionComprobacion = try http.crearPeticion(
            ruta: "/rest/v1/profiles?username=eq.\(ConfiguracionSupabase.codificarValorConsulta(aliasLimpio))&select=id",
            metodo: "GET",
            usarTokenUsuario: false
        )
        if let (arrObj, _) = try? await http.ejecutarJSON(peticionComprobacion),
           let arr = arrObj as? [[String: Any]], !arr.isEmpty {
            throw NSError(domain: "SupabaseAuth", code: 409, userInfo: [NSLocalizedDescriptionKey: GestorIdioma.compartido.texto("El nombre de usuario ya está en uso.")])
        }

        let peticion = try http.crearPeticion(
            ruta: "/auth/v1/signup",
            metodo: "POST",
            cuerpo: [
                "email": correoLimpio,
                "password": contrasena,
                "data": ["name": nombreCompleto, "full_name": nombreCompleto, "username": aliasLimpio]
            ],
            usarTokenUsuario: false
        )
        let (objeto, resp) = try await http.ejecutarJSON(peticion)
        guard let dict = objeto as? [String: Any] else { throw URLError(.cannotParseResponse) }
        guard (200..<300).contains(resp.statusCode) else {
            let mensaje = (dict["error_description"] as? String) ?? (dict["msg"] as? String) ?? GestorIdioma.compartido.texto("No se pudo completar el registro")
            throw NSError(domain: "SupabaseAuth", code: resp.statusCode, userInfo: [NSLocalizedDescriptionKey: mensaje])
        }

        if let acceso = dict["access_token"] as? String, !acceso.isEmpty,
           let usuarioDict = dict["user"] as? [String: Any],
           let uid = usuarioDict["id"] as? String {
            let expiraEnSeg = (dict["expires_in"] as? NSNumber)?.doubleValue ?? 3600
            let perfil = PerfilUsuario(id: uid, nombre: nombreCompleto, nombreUsuario: aliasLimpio, correo: correoLimpio)
            almacen.guardarSesion(
                tokenAcceso: acceso,
                tokenRefresco: dict["refresh_token"] as? String ?? "",
                expiraEn: Date().timeIntervalSince1970 + expiraEnSeg,
                perfil: perfil
            )

            _ = try? await http.ejecutarJSONAutenticado(
                ruta: "/rest/v1/profiles",
                metodo: "POST",
                cuerpo: ["id": uid, "username": aliasLimpio, "name": nombreCompleto, "email": correoLimpio],
                cabeceraPrefer: "resolution=merge-duplicates"
            )
            return perfil
        }

        return try await iniciarSesion(correo: correoLimpio, contrasena: contrasena)
    }

    /**
     * Descarga desde la tabla profiles el nombre, alias, correo y clave Real-Debrid actualizados de la cuenta.
     *
     * @param perfilRespaldo Perfil local usado como respaldo si algún campo viene vacío.
     * @return Tupla con el PerfilUsuario actualizado y la clave de Real-Debrid (o nil).
     */
    func obtenerPerfil(perfilRespaldo: PerfilUsuario?) async -> (PerfilUsuario?, String?) {
        guard let uid = almacen.idUsuario, !uid.isEmpty else { return (nil, nil) }
        do {
            let (objeto, resp) = try await http.ejecutarJSONAutenticado(
                ruta: "/rest/v1/profiles?id=eq.\(ConfiguracionSupabase.codificarValorConsulta(uid))&select=id,name,username,email,real_debrid_key"
            )
            guard (200..<300).contains(resp.statusCode),
                  let arr = objeto as? [[String: Any]],
                  let fila = arr.first else {
                return (perfilRespaldo, almacen.claveRealDebrid)
            }

            let nombre = ConfiguracionSupabase.textoNoVacio(fila["name"]) ?? perfilRespaldo?.nombre
            let alias = ConfiguracionSupabase.textoNoVacio(fila["username"]) ?? perfilRespaldo?.nombreUsuario
            let correo = ConfiguracionSupabase.textoNoVacio(fila["email"]) ?? perfilRespaldo?.correo
            let claveRd = (fila["real_debrid_key"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

            almacen.actualizarPerfil(nombre: nombre, nombreUsuario: alias, correo: correo, claveRealDebrid: claveRd)
            let perfilActualizado = PerfilUsuario(id: uid, nombre: nombre, nombreUsuario: alias, correo: correo)
            return (perfilActualizado, claveRd.isEmpty ? nil : claveRd)
        } catch {
            print("[Supabase] Error sincronizando perfil: \(error.localizedDescription)")
            return (perfilRespaldo, almacen.claveRealDebrid)
        }
    }
}
