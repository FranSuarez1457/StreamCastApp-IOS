import SwiftUI

/// Superposición minimalista de controles del reproductor (barra superior con PiP/Externo/Pistas/Cast, Play/Pause central y barra inferior).
struct ControlesReproductor: View {
    let titulo: String
    let nombreCastActivo: String?
    let hayCastActivo: Bool
    let pipDisponible: Bool
    let estaReproduciendo: Bool
    let segundosActuales: Double
    let segundosTotales: Double
    @Binding var estaArrastrandoBarra: Bool
    @Binding var posicionBarra: Double

    let alVolver: () -> Void
    let alAlternarPiP: () -> Void
    let alAbrirExterno: () -> Void
    let alAbrirPistas: () -> Void
    let alAbrirCast: () -> Void
    let alAlternarReproduccion: () -> Void
    let alCambiarEdicionBarra: (Bool) -> Void

    var body: some View {
        VStack {
            // Barra superior
            HStack(spacing: 10) {
                Button(action: alVolver) {
                    Image(systemName: "chevron.left.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.white, Color.black.opacity(0.6))
                }
                .accessibilityLabel(LocalizedStringKey("Volver"))

                VStack(alignment: .leading, spacing: 2) {
                    Text(titulo)
                        .font(.subheadline.bold())
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    if let nombreCast = nombreCastActivo {
                        Text(GestorIdioma.compartido.texto("enviando_a_formato", nombreCast))
                            .font(.caption2.bold())
                            .foregroundStyle(Color.naranjaCast)
                    }
                }

                Spacer()

                if pipDisponible {
                    Button(action: alAlternarPiP) {
                        Image(systemName: "pip.enter")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(8)
                            .background(Color.black.opacity(0.55))
                            .clipShape(Circle())
                    }
                    .accessibilityLabel("Imagen dentro de imagen")
                }

                Button(action: alAbrirExterno) {
                    Image(systemName: "arrow.up.forward.app")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(8)
                        .background(Color.black.opacity(0.55))
                        .clipShape(Circle())
                }
                .accessibilityLabel("Abrir en reproductor externo")

                Button(action: alAbrirPistas) {
                    Image(systemName: "captions.bubble.fill")
                        .font(.title3)
                        .foregroundStyle(.white)
                        .padding(8)
                        .background(Color.black.opacity(0.55))
                        .clipShape(Circle())
                }
                .accessibilityLabel("Audio y subtítulos")

                Button(action: alAbrirCast) {
                    Image(systemName: hayCastActivo ? "tv.badge.wifi.fill" : "tv.badge.wifi")
                        .font(.title3)
                        .foregroundStyle(hayCastActivo ? Color.naranjaCast : .white)
                        .padding(8)
                        .background(Color.black.opacity(0.55))
                        .clipShape(Circle())
                }
                .accessibilityLabel("Enviar pantalla")
            }
            .padding(.horizontal, 18)
            .padding(.top, 14)

            Spacer()

            // Único botón central: Play / Pause (adelantar/retroceder con doble toque)
            Button(action: alAlternarReproduccion) {
                Image(systemName: estaReproduciendo ? "pause.circle.fill" : "play.circle.fill")
                    .font(.system(size: 64))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.6), radius: 10, y: 4)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(LocalizedStringKey(estaReproduciendo ? "Pausar" : "Reproducir"))

            Spacer()

            // Barra inferior de progreso con duración real sincronizada
            VStack(spacing: 6) {
                Slider(
                    value: Binding(
                        get: { estaArrastrandoBarra ? posicionBarra : segundosActuales },
                        set: { posicionBarra = $0 }
                    ),
                    in: 0...max(segundosTotales, 1),
                    onEditingChanged: alCambiarEdicionBarra
                )
                .tint(.acentoPrincipalBrillante)

                HStack {
                    Text(formatearTiempo(estaArrastrandoBarra ? posicionBarra : segundosActuales))
                    Spacer()
                    Text(formatearTiempo(segundosTotales))
                }
                .font(.caption.monospacedDigit())
                .foregroundStyle(Color.white.opacity(0.85))
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 18)
        }
        .background(
            LinearGradient(
                colors: [Color.black.opacity(0.65), .clear, Color.black.opacity(0.75)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
            .allowsHitTesting(false)
        )
    }

    /**
     * Formatea una duración en segundos al formato reloj "MM:SS" o "H:MM:SS".
     *
     * @param segundos Cantidad de segundos a formatear.
     * @return Cadena legible de tiempo (por ejemplo, "1:24:09" o "04:15").
     */
    private func formatearTiempo(_ segundos: Double) -> String {
        guard segundos.isFinite && segundos >= 0 else { return "00:00" }
        let total = Int(segundos)
        let horas = total / 3600
        let minutos = (total % 3600) / 60
        let segs = total % 60
        return horas > 0 ? String(format: "%d:%02d:%02d", horas, minutos, segs) : String(format: "%02d:%02d", minutos, segs)
    }
}
