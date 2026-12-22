import SwiftUI

/// Botón unificado de barra superior para abrir el selector de dispositivos Google Cast (Chromecast) y AirPlay.
struct BotonDispositivosCast: View {
    @ObservedObject private var gestorCast = GestorCast.compartido
    @State private var mostrarHoja = false

    var body: some View {
        Button {
            mostrarHoja = true
        } label: {
            Image(systemName: gestorCast.hayCastActivo ? "tv.badge.wifi.fill" : "tv.badge.wifi")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(gestorCast.hayCastActivo ? Color.naranjaCast : Color.white)
                .frame(width: 32, height: 32)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Enviar pantalla (Google Cast y AirPlay)")
        .sheet(isPresented: $mostrarHoja) {
            HojaDispositivosCast()
        }
    }
}
