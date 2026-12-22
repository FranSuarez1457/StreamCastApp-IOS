import Foundation

/// Representa un perfil individual dentro de una cuenta de usuario (`account_profiles` en Supabase).
struct PerfilCuenta: Identifiable, Codable, Hashable {
    let id: String
    let idUsuario: String
    var nombre: String
    var colorAvatar: String
    var esInfantil: Bool

    enum CodingKeys: String, CodingKey {
        case id
        case idUsuario = "user_id"
        case nombre = "name"
        case colorAvatar = "avatar_color"
        case esInfantil = "is_kids"
    }
}
