import SwiftUI

/// Campo de texto reutilizable con icono izquierdo y estilo oscuro Amethyst para formularios de acceso.
struct CampoTextoAcceso: View {
    let titulo: String
    @Binding var texto: String
    let icono: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icono)
                .foregroundStyle(Color.textoSecundario)
                .frame(width: 20)
            TextField(LocalizedStringKey(titulo), text: $texto)
                .foregroundStyle(Color.textoPrincipal)
                .autocorrectionDisabled()
        }
        .padding(12)
        .background(Color.superficieOscura)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

/// Campo de contraseña seguro reutilizable con icono izquierdo y estilo oscuro Amethyst.
struct CampoClaveAcceso: View {
    let titulo: String
    @Binding var texto: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "lock")
                .foregroundStyle(Color.textoSecundario)
                .frame(width: 20)
            SecureField(LocalizedStringKey(titulo), text: $texto)
                .foregroundStyle(Color.textoPrincipal)
        }
        .padding(12)
        .background(Color.superficieOscura)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}
