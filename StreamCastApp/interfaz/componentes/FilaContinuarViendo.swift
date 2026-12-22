import SwiftUI

/// Carrusel horizontal "Continuar viendo" con barra de progreso, minutos restantes y botón para quitar elementos.
struct FilaContinuarViendo: View {
    let elementos: [EntidadMultimediaLocal]
    let alReanudar: (EntidadMultimediaLocal) -> Void
    let alEliminar: (EntidadMultimediaLocal) -> Void

    var body: some View {
        if !elementos.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("Continuar viendo")
                    .font(.headline.bold())
                    .foregroundStyle(Color.textoPrincipal)
                    .padding(.horizontal, 16)

                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 12) {
                        ForEach(elementos) { entidad in
                            TarjetaContinuarViendo(
                                entidad: entidad,
                                alPulsar: { alReanudar(entidad) },
                                alEliminar: { alEliminar(entidad) }
                            )
                        }
                    }
                    .padding(.horizontal, 16)
                }
            }
        }
    }
}

/// Tarjeta individual dentro del carrusel "Continuar viendo".
private struct TarjetaContinuarViendo: View {
    let entidad: EntidadMultimediaLocal
    let alPulsar: () -> Void
    let alEliminar: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack(alignment: .topTrailing) {
                Button(action: alPulsar) {
                    ZStack(alignment: .bottom) {
                        AsyncImage(url: URL(string: entidad.urlPoster ?? "")) { fase in
                            switch fase {
                            case .success(let imagen):
                                imagen.resizable().scaledToFill()
                            default:
                                Rectangle().fill(Color.tarjetaOscura)
                            }
                        }
                        .frame(width: 185, height: 105)
                        .clipped()

                        Color.black.opacity(0.3)

                        Image(systemName: "play.circle.fill")
                            .font(.system(size: 36))
                            .foregroundStyle(.white.opacity(0.92))
                            .frame(maxHeight: .infinity)

                        GeometryReader { geometria in
                            ZStack(alignment: .leading) {
                                Rectangle().fill(Color.white.opacity(0.25))
                                Rectangle()
                                    .fill(Color.acentoPrincipalBrillante)
                                    .frame(width: geometria.size.width * entidad.fraccionProgreso)
                            }
                        }
                        .frame(height: 4)
                    }
                    .frame(width: 185, height: 105)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)

                Button(action: alEliminar) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(.white, Color.black.opacity(0.75))
                }
                .padding(6)
                .accessibilityLabel(LocalizedStringKey("Quitar de Continuar viendo"))
            }

            Text(entidad.titulo ?? "Sin título")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.textoPrincipal)
                .lineLimit(1)
                .frame(width: 185, alignment: .leading)

            let subtitulo = entidad.textoSubtituloContinuarViendo
            if !subtitulo.isEmpty {
                Text(subtitulo)
                    .font(.caption2)
                    .foregroundStyle(Color.textoSecundario)
            }
        }
    }
}
