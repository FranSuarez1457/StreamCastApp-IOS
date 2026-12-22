import SwiftUI

/// Tarjeta editorial con imagen panorámica oscurecida, etiqueta superior y título localizado para la cuadrícula de Explorar.
struct TarjetaColeccionExplorar: View {
    let coleccion: ColeccionExplorar
    @ObservedObject private var gestorIdioma = GestorIdioma.compartido

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Color.tarjetaOscura
                .overlay {
                    AsyncImage(url: URL(string: coleccion.urlImagen)) { fase in
                        switch fase {
                        case .success(let imagen):
                            imagen.resizable().scaledToFill()
                        default:
                            Color.tarjetaOscura
                        }
                    }
                    .allowsHitTesting(false)
                }
                .clipped()

            LinearGradient(
                colors: [Color.black.opacity(0.25), Color.black.opacity(0.88)],
                startPoint: .top,
                endPoint: .bottom
            )
            .allowsHitTesting(false)

            VStack(alignment: .leading, spacing: 3) {
                Text(gestorIdioma.texto(coleccion.etiqueta))
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.acentoPrincipal.opacity(0.85))
                    .clipShape(Capsule())

                Text(gestorIdioma.texto(coleccion.titulo))
                    .font(.subheadline.bold())
                    .foregroundStyle(.white)
                    .lineLimit(1)

                Text(gestorIdioma.texto(coleccion.subtitulo))
                    .font(.caption2)
                    .foregroundStyle(Color.textoSecundario)
                    .lineLimit(1)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(height: 115)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
    }
}
