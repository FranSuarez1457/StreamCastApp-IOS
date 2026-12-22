import SwiftUI

/// Vista reutilizable para estados sin conexión o errores de red con botón de reintento.
struct VistaSinConexion: View {
    let mensaje: String
    let alReintentar: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "wifi.slash")
                .font(.system(size: 46))
                .foregroundStyle(Color.acentoPrincipalResplandor)
            Text(mensaje)
                .font(.subheadline)
                .foregroundStyle(Color.textoSecundario)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            Button(action: alReintentar) {
                Text("Reintentar conexión")
                    .font(.subheadline.bold())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .background(Color.acentoPrincipal)
                    .clipShape(Capsule())
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
