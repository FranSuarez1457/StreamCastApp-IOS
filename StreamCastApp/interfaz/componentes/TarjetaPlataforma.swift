import SwiftUI

/// Tarjeta clicable con el logotipo de una plataforma de streaming para navegar a su catálogo.
struct TarjetaPlataforma: View {
    let plataforma: Plataforma
    let alPulsar: () -> Void

    var body: some View {
        Button(action: alPulsar) {
            ZStack {
                Image(plataforma.nombreRecurso)
                    .resizable()
                    .scaledToFit()
                    .padding(10)
            }
            .frame(width: 110, height: 65)
            .tarjetaAmatista(radioEsquina: 12)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(plataforma.nombre)
    }
}
