import Foundation

/// Servicio dedicado al CRUD de perfiles por cuenta (`account_profiles`) y aprobación de inicio QR en TV (`tv_login_sessions`).
@MainActor
final class FuenteDatosPerfilesCuentaSupabase {
    private let http: ClienteHttpSupabase
    private let almacen: AlmacenSesionSupabase

    init(http: ClienteHttpSupabase, almacen: AlmacenSesionSupabase) {
        self.http = http
        self.almacen = almacen
    }

    func obtenerPerfiles() async throws -> [PerfilCuenta] {
        guard let uid = almacen.idUsuario, !uid.isEmpty else { return [] }
        let uidCod = AyudanteConsultasSupabase.codificarValorConsulta(uid)
        let (objeto, resp) = try await http.ejecutarJSONAutenticado(
            ruta: "/rest/v1/account_profiles?user_id=eq.\(uidCod)&order=created_at.asc&select=*"
        )
        try http.asegurarExito(objeto, resp)
        guard let arr = objeto as? [[String: Any]] else { return [] }
        return arr.compactMap { parsearPerfil($0, idUsuarioRespaldo: uid) }
    }

    func crearPerfil(
        nombre: String,
        colorAvatar: String = "#8B5CF6",
        esInfantil: Bool = false
    ) async throws -> PerfilCuenta {
        guard let uid = almacen.idUsuario, !uid.isEmpty else {
            throw URLError(.userAuthenticationRequired)
        }
        let nombreLimpio = nombre.trimmingCharacters(in: .whitespacesAndNewlines)
        let cuerpo: [String: Any] = [
            "user_id": uid,
            "name": nombreLimpio,
            "avatar_color": colorAvatar,
            "is_kids": esInfantil
        ]
        let (objeto, resp) = try await http.ejecutarJSONAutenticado(
            ruta: "/rest/v1/account_profiles",
            metodo: "POST",
            cuerpo: cuerpo,
            cabeceraPrefer: "return=representation"
        )
        try http.asegurarExito(objeto, resp)
        if let arr = objeto as? [[String: Any]], let primero = arr.first,
           let perfil = parsearPerfil(primero, idUsuarioRespaldo: uid) {
            return perfil
        }
        return PerfilCuenta(
            id: UUID().uuidString,
            idUsuario: uid,
            nombre: nombreLimpio,
            colorAvatar: colorAvatar,
            esInfantil: esInfantil
        )
    }

    func actualizarPerfil(
        idPerfil: String,
        nombre: String,
        colorAvatar: String,
        esInfantil: Bool
    ) async throws {
        guard let uid = almacen.idUsuario, !uid.isEmpty else {
            throw URLError(.userAuthenticationRequired)
        }
        let pidCod = AyudanteConsultasSupabase.codificarValorConsulta(idPerfil)
        let uidCod = AyudanteConsultasSupabase.codificarValorConsulta(uid)
        let cuerpo: [String: Any] = [
            "name": nombre.trimmingCharacters(in: .whitespacesAndNewlines),
            "avatar_color": colorAvatar,
            "is_kids": esInfantil
        ]
        let (objeto, resp) = try await http.ejecutarJSONAutenticado(
            ruta: "/rest/v1/account_profiles?id=eq.\(pidCod)&user_id=eq.\(uidCod)",
            metodo: "PATCH",
            cuerpo: cuerpo
        )
        try http.asegurarExito(objeto, resp)
    }

    func eliminarPerfil(idPerfil: String) async throws {
        guard let uid = almacen.idUsuario, !uid.isEmpty else {
            throw URLError(.userAuthenticationRequired)
        }
        let pidCod = AyudanteConsultasSupabase.codificarValorConsulta(idPerfil)
        let uidCod = AyudanteConsultasSupabase.codificarValorConsulta(uid)
        let (objeto, resp) = try await http.ejecutarJSONAutenticado(
            ruta: "/rest/v1/account_profiles?id=eq.\(pidCod)&user_id=eq.\(uidCod)",
            metodo: "DELETE"
        )
        try http.asegurarExito(objeto, resp)
        if almacen.idPerfilActivo == idPerfil {
            almacen.limpiarPerfilActivo()
        }
    }

    private func parsearPerfil(_ fila: [String: Any], idUsuarioRespaldo: String) -> PerfilCuenta? {
        guard let id = AyudanteConsultasSupabase.textoNoVacio(fila["id"]) else { return nil }
        let uid = AyudanteConsultasSupabase.textoNoVacio(fila["user_id"]) ?? idUsuarioRespaldo
        let nombre = AyudanteConsultasSupabase.textoNoVacio(fila["name"]) ?? "Perfil"
        let color = AyudanteConsultasSupabase.textoNoVacio(fila["avatar_color"]) ?? "#8B5CF6"
        let infantil = fila["is_kids"] as? Bool ?? false
        return PerfilCuenta(id: id, idUsuario: uid, nombre: nombre, colorAvatar: color, esInfantil: infantil)
    }
}
