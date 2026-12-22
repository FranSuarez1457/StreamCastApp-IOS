import Foundation

/// Representa una plataforma de streaming OTT disponible en España (TMDB región ES).
struct Plataforma: Identifiable, Hashable {
    var id: Int { idProveedor }
    let nombre: String
    let idProveedor: Int
    let nombreRecurso: String

    static let todasLasPlataformas: [Plataforma] = [
        Plataforma(nombre: "Netflix", idProveedor: 8, nombreRecurso: "logo_netflix"),
        Plataforma(nombre: "Max (HBO)", idProveedor: 1899, nombreRecurso: "logo_max"),
        Plataforma(nombre: "Prime Video", idProveedor: 119, nombreRecurso: "logo_prime_video"),
        Plataforma(nombre: "Disney+", idProveedor: 337, nombreRecurso: "logo_disney"),
        Plataforma(nombre: "Apple TV+", idProveedor: 350, nombreRecurso: "logo_apple_tv"),
        Plataforma(nombre: "SkyShowtime", idProveedor: 1773, nombreRecurso: "logo_skyshowtime"),
        Plataforma(nombre: "Movistar+", idProveedor: 149, nombreRecurso: "logo_movistar"),
        Plataforma(nombre: "Filmin", idProveedor: 63, nombreRecurso: "logo_filmin")
    ]
}
