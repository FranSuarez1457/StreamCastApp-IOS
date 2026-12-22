import SwiftUI

/// Modificador visual que aplica el estilo de tarjeta oscura Amethyst Cinema con borde sutil.
struct EstiloTarjetaAmatista: ViewModifier {
    var radioEsquina: CGFloat = 12

    /**
     * Aplica el fondo oscuro, el recorte con bordes redondeados y el contorno sutil a la vista recibida.
     *
     * @param content Vista de contenido original sobre la que se aplica el modificador.
     * @return Vista estilizada con la apariencia de tarjeta Amethyst Cinema.
     */
    func body(content: Content) -> some View {
        content
            .background(Color.tarjetaOscura)
            .clipShape(RoundedRectangle(cornerRadius: radioEsquina, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radioEsquina, style: .continuous)
                    .stroke(Color.white.opacity(0.06), lineWidth: 1)
            )
    }
}

/// Extensiones de estilo del tema Amethyst Cinema aplicables a cualquier vista SwiftUI.
extension View {
    /**
     * Modificador de conveniencia para aplicar el estilo de tarjeta Amethyst Cinema a cualquier vista.
     *
     * @param radioEsquina Radio de las esquinas redondeadas en puntos (por defecto 12).
     * @return Vista modificada con EstiloTarjetaAmatista.
     */
    func tarjetaAmatista(radioEsquina: CGFloat = 12) -> some View {
        modifier(EstiloTarjetaAmatista(radioEsquina: radioEsquina))
    }
}
