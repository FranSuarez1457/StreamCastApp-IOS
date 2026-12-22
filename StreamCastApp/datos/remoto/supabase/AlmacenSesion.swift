import Foundation

/// Gestiona la persistencia local cifrada en Keychain (tokens JWT y clave Real-Debrid) y metadatos de perfil en UserDefaults.
typealias AlmacenSesionSupabase = AlmacenSesion
final class AlmacenSesion {
    private let preferencias = UserDefaults.standard
    private let keychain = AlmacenKeychain.compartido

    private enum Claves {
        static let tokenAcceso = "sb_access_token"
        static let tokenRefresco = "sb_refresh_token"
        static let expiraEn = "sb_expires_at"
        static let idUsuario = "sb_user_id"
        static let correoUsuario = "sb_user_email"
        static let nombreUsuarioVisible = "sb_user_name"
        static let aliasUsuario = "sb_user_username"
        static let claveRealDebrid = "sb_real_debrid_key"
        static let prefijoCacheVistos = "sb_cached_watched_"
        static let prefijoCacheEpisodiosVistos = "sb_cached_watched_eps_"
        static let idPerfilActivo = "sb_active_profile_id"
        static let nombrePerfilActivo = "sb_active_profile_name"
        static let colorPerfilActivo = "sb_active_profile_color"
        static let esPerfilInfantilActivo = "sb_active_profile_is_kids"
    }

    /**
     * Inicializa el almacén migrando automáticamente secretos heredados en UserDefaults hacia el Keychain cifrado de iOS.
     */
    init() {
        migrarSecretosHeredadosAKeychain()
    }

    /**
     * Traslada tokens y claves API antiguas desde UserDefaults hacia AlmacenKeychain y elimina sus copias en texto plano.
     */
    private func migrarSecretosHeredadosAKeychain() {
        for clave in [Claves.tokenAcceso, Claves.tokenRefresco, Claves.claveRealDebrid] {
            if let valorAntiguo = preferencias.string(forKey: clave), !valorAntiguo.isEmpty {
                if keychain.leer(clave: clave) == nil {
                    keychain.guardar(valorAntiguo, clave: clave)
                }
                preferencias.removeObject(forKey: clave)
            }
        }
    }

    /**
     * Devuelve el token de acceso JWT guardado de forma cifrada en el Keychain.
     *
     * @return Token JWT actual o nil si no existe sesión.
     */
    var tokenAcceso: String? {
        keychain.leer(clave: Claves.tokenAcceso)
    }

    /**
     * Devuelve el token de refresco guardado de forma cifrada en el Keychain.
     *
     * @return Refresh token actual o nil si no existe sesión.
     */
    var tokenRefresco: String? {
        keychain.leer(clave: Claves.tokenRefresco)
    }

    /**
     * Devuelve el identificador único del usuario autenticado actualmente.
     *
     * @return UUID del usuario en Supabase o nil si no hay sesión iniciada.
     */
    var idUsuario: String? {
        preferencias.string(forKey: Claves.idUsuario)
    }

    var correoUsuario: String {
        preferencias.string(forKey: Claves.correoUsuario) ?? ""
    }

    var idPerfilActivo: String? {
        let valor = preferencias.string(forKey: Claves.idPerfilActivo)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return valor.isEmpty ? nil : valor
    }

    var nombrePerfilActivo: String {
        preferencias.string(forKey: Claves.nombrePerfilActivo) ?? ""
    }

    var colorPerfilActivo: String {
        let valor = preferencias.string(forKey: Claves.colorPerfilActivo)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return valor.isEmpty ? "#8B5CF6" : valor
    }

    var esPerfilActivoInfantil: Bool {
        preferencias.bool(forKey: Claves.esPerfilInfantilActivo)
    }

    func cargarPerfilActivoGuardado() -> PerfilCuenta? {
        guard let pid = idPerfilActivo, let uid = idUsuario, !uid.isEmpty else { return nil }
        return PerfilCuenta(
            id: pid,
            idUsuario: uid,
            nombre: nombrePerfilActivo.isEmpty ? "Perfil" : nombrePerfilActivo,
            colorAvatar: colorPerfilActivo,
            esInfantil: esPerfilActivoInfantil
        )
    }

    func guardarPerfilActivo(_ perfil: PerfilCuenta) {
        preferencias.set(perfil.id, forKey: Claves.idPerfilActivo)
        preferencias.set(perfil.nombre, forKey: Claves.nombrePerfilActivo)
        preferencias.set(perfil.colorAvatar, forKey: Claves.colorPerfilActivo)
        preferencias.set(perfil.esInfantil, forKey: Claves.esPerfilInfantilActivo)
    }

    func limpiarPerfilActivo() {
        [
            Claves.idPerfilActivo,
            Claves.nombrePerfilActivo,
            Claves.colorPerfilActivo,
            Claves.esPerfilInfantilActivo
        ].forEach { preferencias.removeObject(forKey: $0) }
    }

    /**
     * Devuelve o actualiza la fecha de expiración Unix (segundos) almacenada para el JWT actual.
     *
     * @return Marca temporal en segundos Unix, o 0 si aún no se ha registrado.
     */
    var expiraEn: Double {
        get { preferencias.double(forKey: Claves.expiraEn) }
        set { preferencias.set(newValue, forKey: Claves.expiraEn) }
    }

    /**
     * Devuelve la API Key de Real-Debrid almacenada de forma cifrada en el Keychain para la sesión activa.
     *
     * @return Clave limpia de Real-Debrid o nil si está vacía.
     */
    var claveRealDebrid: String? {
        let valor = keychain.leer(clave: Claves.claveRealDebrid)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return valor.isEmpty ? nil : valor
    }

    /**
     * Carga el perfil del usuario si existe una sesión válida guardada con token cifrado en Keychain.
     *
     * @return Instancia PerfilUsuario si hay token e idUsuario válidos, o nil en caso contrario.
     */
    func cargarPerfilGuardado() -> PerfilUsuario? {
        guard let token = tokenAcceso, !token.isEmpty,
              let uid = idUsuario, !uid.isEmpty else {
            return nil
        }
        return PerfilUsuario(
            id: uid,
            nombre: preferencias.string(forKey: Claves.nombreUsuarioVisible),
            nombreUsuario: preferencias.string(forKey: Claves.aliasUsuario),
            correo: preferencias.string(forKey: Claves.correoUsuario)
        )
    }

    /**
     * Guarda los tokens en el Keychain cifrado y los metadatos públicos del perfil en UserDefaults tras iniciar sesión o registrarse.
     *
     * @param tokenAcceso Token JWT de acceso.
     * @param tokenRefresco Token de refresco para renovaciones automáticas.
     * @param expiraEn Marca temporal Unix de caducidad del JWT.
     * @param perfil Perfil PerfilUsuario del usuario autenticado.
     */
    func guardarSesion(tokenAcceso: String, tokenRefresco: String, expiraEn: Double, perfil: PerfilUsuario) {
        keychain.guardar(tokenAcceso, clave: Claves.tokenAcceso)
        keychain.guardar(tokenRefresco, clave: Claves.tokenRefresco)
        preferencias.set(expiraEn, forKey: Claves.expiraEn)
        preferencias.set(perfil.id, forKey: Claves.idUsuario)
        preferencias.set(perfil.correo ?? "", forKey: Claves.correoUsuario)
        preferencias.set(perfil.nombre ?? "", forKey: Claves.nombreUsuarioVisible)
        preferencias.set(perfil.nombreUsuario ?? "", forKey: Claves.aliasUsuario)
        keychain.eliminar(clave: Claves.claveRealDebrid)
    }

    /**
     * Actualiza únicamente los tokens JWT en Keychain tras una renovación silenciosa.
     *
     * @param tokenAcceso Nuevo token de acceso.
     * @param tokenRefresco Nuevo token de refresco.
     * @param expiraEn Nueva marca temporal Unix de expiración.
     */
    func actualizarTokens(tokenAcceso: String, tokenRefresco: String, expiraEn: Double) {
        keychain.guardar(tokenAcceso, clave: Claves.tokenAcceso)
        keychain.guardar(tokenRefresco, clave: Claves.tokenRefresco)
        preferencias.set(expiraEn, forKey: Claves.expiraEn)
    }

    /**
     * Actualiza los campos de perfil y la clave Real-Debrid cifrada sincronizados desde la tabla profiles.
     *
     * @param nombre Nombre completo opcional.
     * @param nombreUsuario Alias de usuario opcional.
     * @param correo Correo electrónico opcional.
     * @param claveRealDebrid Clave de Real-Debrid opcional.
     */
    func actualizarPerfil(nombre: String?, nombreUsuario: String?, correo: String?, claveRealDebrid: String?) {
        if let nombre { preferencias.set(nombre, forKey: Claves.nombreUsuarioVisible) }
        if let nombreUsuario { preferencias.set(nombreUsuario, forKey: Claves.aliasUsuario) }
        if let correo { preferencias.set(correo, forKey: Claves.correoUsuario) }
        if let claveRealDebrid {
            keychain.guardar(claveRealDebrid, clave: Claves.claveRealDebrid)
        }
    }

    /**
     * Guarda de forma cifrada en Keychain la API Key de Real-Debrid limpia.
     *
     * @param clave Clave limpia de Real-Debrid (o cadena vacía para borrarla).
     */
    func guardarClaveRealDebrid(_ clave: String) {
        keychain.guardar(clave, clave: Claves.claveRealDebrid)
    }

    /**
     * Elimina todos los tokens del Keychain, datos de perfil y clave Real-Debrid al cerrar sesión.
     */
    func limpiarSesion() {
        keychain.eliminar(clave: Claves.tokenAcceso)
        keychain.eliminar(clave: Claves.tokenRefresco)
        keychain.eliminar(clave: Claves.claveRealDebrid)
        limpiarPerfilActivo()
        [
            Claves.tokenAcceso, Claves.tokenRefresco, Claves.expiraEn,
            Claves.idUsuario, Claves.correoUsuario, Claves.nombreUsuarioVisible, Claves.aliasUsuario, Claves.claveRealDebrid
        ].forEach {
            preferencias.removeObject(forKey: $0)
        }
    }

    private func claveCacheVistos(uid: String) -> String {
        let pid = idPerfilActivo ?? "default"
        return "\(Claves.prefijoCacheVistos)\(uid)_\(pid)"
    }

    private func claveCacheEpisodiosVistos(claveSerie: String) -> String {
        let pid = idPerfilActivo ?? "default"
        return "\(Claves.prefijoCacheEpisodiosVistos)\(pid)_\(claveSerie)"
    }

    func cargarEpisodiosVistosEnCache(claveSerie: String) -> Set<String> {
        let lista = preferencias.stringArray(forKey: claveCacheEpisodiosVistos(claveSerie: claveSerie)) ?? []
        return Set(lista)
    }

    func guardarEpisodiosVistosEnCache(_ episodios: Set<String>, claveSerie: String) {
        preferencias.set(Array(episodios), forKey: claveCacheEpisodiosVistos(claveSerie: claveSerie))
    }

    /**
     * Recupera la caché local de títulos vistos perteneciente a un usuario y perfil concretos.
     *
     * @param uid Identificador único del usuario en Supabase.
     * @return Arreglo de ElementoMultimedia cacheados o vacío si no existen datos.
     */
    func cargarVistosEnCache(uid: String) -> [ElementoMultimedia] {
        guard let datos = preferencias.data(forKey: claveCacheVistos(uid: uid)),
              let elementos = try? JSONDecoder().decode([ElementoMultimedia].self, from: datos) else {
            return []
        }
        return elementos
    }

    /**
     * Persiste la caché JSON de títulos vistos para un usuario y perfil concretos.
     *
     * @param elementos Arreglo de ElementoMultimedia vistos a guardar.
     * @param uid Identificador único del usuario propietario.
     */
    func guardarVistosEnCache(_ elementos: [ElementoMultimedia], uid: String) {
        if let datos = try? JSONEncoder().encode(elementos) {
            preferencias.set(datos, forKey: claveCacheVistos(uid: uid))
        }
    }
}
