import SwiftUI

/// Pantalla de inicio de sesión y registro de cuentas contra Supabase Auth.
struct PantallaLogin: View {
    @EnvironmentObject var supabase: ClienteSupabase
    @EnvironmentObject var idioma: GestorIdioma

    @State private var modoRegistro = false
    @State private var nombreCompleto = ""
    @State private var nombreUsuario = ""
    @State private var correo = ""
    @State private var contrasena = ""
    @State private var estaCargando = false
    @State private var mensajeError: String? = nil

    var body: some View {
        GeometryReader { geometria in
            ZStack {
                LinearGradient(
                    colors: [Color(hex: 0x210808), Color(hex: 0x10090B), Color(hex: 0x090A0D)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()

                if geometria.size.width >= 900 && geometria.size.width > geometria.size.height * 1.05 {
                    accesoHorizontal(ancho: geometria.size.width, alto: geometria.size.height)
                } else {
                    accesoVertical
                }

                if geometria.size.width >= 700 {
                    selectorIdioma
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                        .padding(.top, 16)
                        .padding(.trailing, 24)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var accesoVertical: some View {
        ScrollView {
            VStack(spacing: 28) {
                VStack(spacing: 12) {
                    logoAplicacion(lado: 96, radio: 22)
                    Text("Cineteca")
                        .font(.largeTitle.bold())
                        .foregroundStyle(Color.textoPrincipal)
                    Text("Tu cine y series en cualquier pantalla")
                        .font(.subheadline)
                        .foregroundStyle(Color.textoSecundario)
                }
                .padding(.top, 40)

                tarjetaFormulario(esHorizontal: false)
                    .padding(.horizontal, 20)
            }
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
    }

    private func accesoHorizontal(ancho: CGFloat, alto: CGFloat) -> some View {
        HStack(spacing: min(48, ancho * 0.045)) {
            VStack(alignment: .leading, spacing: 38) {
                HStack(spacing: 18) {
                    logoAplicacion(lado: 76, radio: 18)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Cineteca")
                            .font(.system(size: 34, weight: .bold))
                            .foregroundStyle(Color.textoPrincipal)
                        Text(textoMarca)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Color.acentoPrincipalResplandor)
                    }
                }

                VStack(alignment: .leading, spacing: 14) {
                    ForEach(ventajasMarca, id: \.self) { ventaja in
                        Text(ventaja)
                            .font(.system(size: 15, weight: .regular))
                            .foregroundStyle(Color.white.opacity(0.88))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 14)

            tarjetaFormulario(esHorizontal: true)
                .frame(width: min(560, ancho * 0.47))
                .frame(maxHeight: min(620, alto * 0.82))
        }
        .padding(.horizontal, max(30, ancho * 0.035))
        .frame(maxWidth: 1480)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func logoAplicacion(lado: CGFloat, radio: CGFloat) -> some View {
        Image("app_logo")
            .resizable()
            .scaledToFit()
            .frame(width: lado, height: lado)
            .clipShape(RoundedRectangle(cornerRadius: radio, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radio, style: .continuous)
                    .stroke(Color.white.opacity(0.12), lineWidth: 1)
            )
            .shadow(color: Color.acentoPrincipal.opacity(0.36), radius: 14, y: 5)
    }

    private func tarjetaFormulario(esHorizontal: Bool) -> some View {
        ScrollView {
            VStack(spacing: esHorizontal ? 17 : 16) {
                if esHorizontal {
                    VStack(spacing: 7) {
                        Text(modoRegistro ? texto("Crear cuenta en Cineteca", "Create your Cineteca account") : texto("Acceso a Cineteca", "Sign in to Cineteca"))
                            .font(.system(size: 21, weight: .bold))
                            .foregroundStyle(Color.textoPrincipal)
                        Text(texto("Introduce tus credenciales para continuar", "Enter your credentials to continue"))
                            .font(.system(size: 13))
                            .foregroundStyle(Color.textoSecundario)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, 4)

                    HStack(spacing: 8) {
                        botonModoFormulario(titulo: "Iniciar Sesión", activo: !modoRegistro) {
                            cambiarModo(registro: false)
                        }
                        botonModoFormulario(titulo: "Crear Cuenta", activo: modoRegistro) {
                            cambiarModo(registro: true)
                        }
                    }
                    .padding(5)
                    .background(Color(hex: 0x11121A))
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                } else {
                    Text(LocalizedStringKey(modoRegistro ? "Crear Cuenta" : "Iniciar Sesión"))
                        .font(.title3.bold())
                        .foregroundStyle(Color.textoPrincipal)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                if modoRegistro {
                    CampoTextoAcceso(titulo: "Nombre completo", texto: $nombreCompleto, icono: "person")
                    CampoTextoAcceso(titulo: "Nombre de usuario", texto: $nombreUsuario, icono: "at")
                        .textInputAutocapitalization(.never)
                }

                CampoTextoAcceso(titulo: "Correo electrónico", texto: $correo, icono: "envelope")
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)

                CampoClaveAcceso(titulo: "Contraseña (mínimo 6 caracteres)", texto: $contrasena)

                if let mensajeError {
                    Text(mensajeError)
                        .font(.caption)
                        .foregroundStyle(Color.acentoSecundario)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                Button {
                    Task { await enviarFormulario() }
                } label: {
                    HStack {
                        if estaCargando {
                            ProgressView().tint(.white)
                        } else {
                            Text(LocalizedStringKey(modoRegistro ? "Registrarse" : (esHorizontal ? "Iniciar Sesión" : "Entrar")))
                                .font(.headline.bold())
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, esHorizontal ? 14 : 14)
                    .background(
                        LinearGradient(
                            colors: [Color.acentoPrincipal, Color.acentoPrincipalBrillante],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .disabled(estaCargando)

                if !esHorizontal {
                    Button {
                        cambiarModo(registro: !modoRegistro)
                    } label: {
                        Text(LocalizedStringKey(modoRegistro ? "¿Ya tienes cuenta? Inicia sesión" : "¿No tienes cuenta? Regístrate"))
                            .font(.subheadline)
                            .foregroundStyle(Color.acentoPrincipalResplandor)
                    }
                    .padding(.top, 4)
                }
            }
            .padding(esHorizontal ? 24 : 22)
            .background(esHorizontal ? Color(hex: 0x11121A) : Color.tarjetaOscura)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color.white.opacity(esHorizontal ? 0.025 : 0.06), lineWidth: 1)
            )
        }
        .scrollIndicators(.hidden)
    }

    private func botonModoFormulario(titulo: String, activo: Bool, accion: @escaping () -> Void) -> some View {
        Button(action: accion) {
            Text(LocalizedStringKey(titulo))
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white.opacity(activo ? 1 : 0.88))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background {
                    if activo {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color.acentoPrincipalBrillante)
                    }
                }
        }
        .buttonStyle(.plain)
    }

    private var selectorIdioma: some View {
        HStack(spacing: 4) {
            Image(systemName: "globe")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Color.textoSecundario)
                .padding(.horizontal, 7)
            botonIdioma("ES", idioma: .espanol)
            botonIdioma("EN", idioma: .ingles)
        }
        .padding(4)
        .background(Color(hex: 0x17171D))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(Color.white.opacity(0.14), lineWidth: 1))
    }

    private func botonIdioma(_ titulo: String, idioma idiomaDestino: IdiomaApp) -> some View {
        let activo = idioma.idiomaSeleccionado == idiomaDestino
        return Button {
            idioma.idiomaSeleccionado = idiomaDestino
        } label: {
            Text(titulo)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(activo ? .white : Color.textoSecundario)
                .frame(minWidth: 34)
                .padding(.horizontal, 5)
                .padding(.vertical, 8)
                .background {
                    if activo {
                        Capsule().fill(Color.acentoPrincipalBrillante)
                    }
                }
        }
        .buttonStyle(.plain)
    }

    private var textoMarca: String {
        texto("Tu cine en casa en alta definición", "Your movies at home in high definition")
    }

    private var ventajasMarca: [String] {
        [
            texto("Películas, Series y Documentales siempre actualizados", "Movies, series and documentaries kept up to date"),
            texto("Compatible con Real-Debrid y servidores de alta velocidad", "Works with Real-Debrid and high-speed servers"),
            texto("Sincronización automática de listas y favoritos en la nube", "Automatically sync lists and favorites to the cloud"),
            texto("Experiencia táctil fluida optimizada para tablets y pantallas grandes", "A smooth touch experience for tablets and large screens")
        ]
    }

    private func texto(_ espanol: String, _ ingles: String) -> String {
        idioma.codigoEfectivo == "en" ? ingles : espanol
    }

    private func cambiarModo(registro: Bool) {
        withAnimation(.easeInOut(duration: 0.18)) {
            modoRegistro = registro
            mensajeError = nil
        }
    }

    /**
     * Valida los campos del formulario y ejecuta el inicio de sesión o el registro contra Supabase Auth.
     */
    private func enviarFormulario() async {
        mensajeError = nil
        let correoLimpio = correo.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !correoLimpio.isEmpty, !contrasena.isEmpty else {
            mensajeError = GestorIdioma.compartido.texto("Introduce correo y contraseña.")
            return
        }
        if modoRegistro && (nombreCompleto.trimmingCharacters(in: .whitespaces).isEmpty || nombreUsuario.trimmingCharacters(in: .whitespaces).isEmpty) {
            mensajeError = GestorIdioma.compartido.texto("Completa nombre y nombre de usuario.")
            return
        }

        estaCargando = true
        do {
            if modoRegistro {
                _ = try await supabase.registrarse(correo: correoLimpio, contrasena: contrasena, nombreCompleto: nombreCompleto, nombreUsuario: nombreUsuario)
            } else {
                _ = try await supabase.iniciarSesion(correo: correoLimpio, contrasena: contrasena)
            }
        } catch {
            mensajeError = error.localizedDescription
        }
        estaCargando = false
    }
}
