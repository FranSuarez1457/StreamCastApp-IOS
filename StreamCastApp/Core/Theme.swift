import SwiftUI

// MARK: - Paleta "Amethyst Cinema"
extension Color {
    static let darkBackground = Color(hex: 0x090A0F)
    static let darkSurface = Color(hex: 0x11131C)
    static let darkCard = Color(hex: 0x161926)
    static let darkCardElevated = Color(hex: 0x222638)

    static let primaryAccent = Color(hex: 0x8B5CF6)
    static let primaryAccentBright = Color(hex: 0xA855F7)
    static let primaryAccentGlow = Color(hex: 0xC084FC)
    static let secondaryAccent = Color(hex: 0xFF007F)

    static let primaryRed = primaryAccent
    static let primaryPurple = primaryAccentBright
    static let accentTeal = Color(hex: 0x06D6A0)

    static let textPrimary = Color.white
    static let textSecondary = Color(hex: 0xB0B3C1)

    static let bottomNavBackground = Color(hex: 0x0D0F17).opacity(0.95)
    static let bottomNavSelected = primaryAccentBright
    static let bottomNavUnselected = Color(hex: 0x7A7E94)

    static let goldYellow = Color(hex: 0xFFD166)
    static let castOrange = Color(hex: 0xFF8C00)

    /**
     * Inicializa un color SwiftUI en espacio sRGB a partir de un valor hexadecimal entero.
     *
     * @param hex Valor hexadecimal de 24 bits en formato 0xRRGGBB.
     * @param alpha Nivel de opacidad entre 0.0 (transparente) y 1.0 (opaco).
     */
    init(hex: UInt, alpha: Double = 1.0) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: alpha
        )
    }
}

struct AmethystCardStyle: ViewModifier {
    var cornerRadius: CGFloat = 12
    var elevated: Bool = false

    /**
     * Aplica el estilo visual de tarjeta Amethyst Cinema con fondo oscuro, esquinas continuas y borde sutil.
     *
     * @param content Vista de contenido original sobre la que se aplica el modificador.
     * @return Vista estilizada con fondo, recorte redondeado y contorno translúcido.
     */
    func body(content: Content) -> some View {
        content
            .background(elevated ? Color.darkCardElevated : Color.darkCard)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(Color.white.opacity(0.06), lineWidth: 1)
            )
    }
}

extension View {
    /**
     * Modificador de conveniencia para aplicar el estilo de tarjeta Amethyst Cinema a cualquier vista.
     *
     * @param cornerRadius Radio de las esquinas redondeadas en puntos (por defecto 12).
     * @param elevated Indica si debe utilizar el tono de tarjeta elevada (true) o estándar (false).
     * @return Vista envuelta con AmethystCardStyle.
     */
    func amethystCard(cornerRadius: CGFloat = 12, elevated: Bool = false) -> some View {
        modifier(AmethystCardStyle(cornerRadius: cornerRadius, elevated: elevated))
    }
}
