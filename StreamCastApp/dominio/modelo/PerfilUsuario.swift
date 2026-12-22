import Foundation

/// Datos básicos de perfil de la cuenta de usuario autenticada en Supabase.
struct PerfilUsuario: Identifiable, Codable, Hashable {
    var id: String
    var nombre: String?
    var nombreUsuario: String?
    var correo: String?
}
