import SwiftUI

/// Paleta de colores del tema oscuro Amethyst Cinema de StreamCastApp.
extension Color {
    static let fondoOscuro = Color(hex: 0x0A0A0F)
    static let superficieOscura = Color(hex: 0x12121A)
    static let tarjetaOscura = Color(hex: 0x181822)
    static let tarjetaOscuraElevada = Color(hex: 0x222230)

    static let acentoPrincipal = Color(hex: 0x6C2BD9)
    static let acentoPrincipalBrillante = Color(hex: 0x9061F9)
    static let acentoPrincipalResplandor = Color(hex: 0xCABFFD)

    static let acentoSecundario = Color(hex: 0xF05252)
    static let acentoTurquesa = Color(hex: 0x0694A2)

    static let textoPrincipal = Color(hex: 0xF9FAFB)
    static let textoSecundario = Color(hex: 0x9CA3AF)
    static let amarilloOro = Color(hex: 0xFACA15)
    static let naranjaCast = Color(hex: 0xFF8C00)
    static let fondoBarraInferior = Color(hex: 0x0F0F16)

    /**
     * Inicializa un color SwiftUI en espacio sRGB a partir de un valor hexadecimal entero.
     *
     * @param hex Valor hexadecimal de 24 bits (por ejemplo, 0x6C2BD9).
     * @param opacidad Opacidad del color entre 0.0 y 1.0 (por defecto 1.0).
     */
    init(hex: UInt, opacidad: Double = 1.0) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: opacidad
        )
    }
}
