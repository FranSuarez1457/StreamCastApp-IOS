import SwiftUI

/// Modificador interno reutilizable que presenta los popups de confirmación cuando un permiso
/// ya fue respondido antes en iOS (desactivado en Perfil o bloqueado en Ajustes de iOS),
/// garantizando que siempre se vuelva a preguntar al usuario al reactivar un permiso revocado.
private struct AlertasReactivacionPermiso<Gestor: GestorPermisoBase>: ViewModifier {
    @ObservedObject var gestor: Gestor
    let titulo: LocalizedStringKey
    let descripcion: LocalizedStringKey
    @Binding var mostrarConfirmacionReactivar: Bool
    @Binding var mostrarAlertaAjustes: Bool
    var alConceder: (() -> Void)? = nil

    func body(content: Content) -> some View {
        content
            .alert(titulo, isPresented: $mostrarConfirmacionReactivar) {
                Button("Permitir") {
                    Task {
                        await gestor.establecerPreferencia(true)
                        if gestor.estaConcedido {
                            alConceder?()
                        }
                    }
                }
                Button("No permitir", role: .cancel) {}
            } message: {
                Text(descripcion)
            }
            .alert(titulo, isPresented: $mostrarAlertaAjustes) {
                Button("Abrir Ajustes") {
                    gestor.abrirAjustesSistema()
                }
                Button("Cancelar", role: .cancel) {}
            } message: {
                Text("Este permiso está desactivado en Ajustes de iOS. Ábrelo en Ajustes para volver a permitirlo.")
            }
    }
}

/// Fila reutilizable de Perfil para cualquier permiso nativo de iOS (interruptor + popup al activar o reactivar + enlace a Ajustes).
struct FilaPermisoSistema<Gestor: GestorPermisoBase>: View {
    @ObservedObject var gestor: Gestor
    let titulo: LocalizedStringKey
    let descripcion: LocalizedStringKey

    @State private var procesando = false
    @State private var mostrarConfirmacionReactivar = false
    @State private var mostrarAlertaAjustes = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Toggle(isOn: Binding(
                    get: { gestor.estaConcedido },
                    set: { nuevoValor in
                        guard !procesando else { return }
                        if !nuevoValor {
                            Task { await gestor.establecerPreferencia(false) }
                            return
                        }
                        Task {
                            procesando = true
                            defer { procesando = false }
                            let resultado = await gestor.verificarParaAccion()
                            switch resultado {
                            case .concedido, .denegadoEnPopup:
                                break
                            case .desactivadoEnPerfil:
                                mostrarConfirmacionReactivar = true
                            case .bloqueadoEnSistema:
                                mostrarAlertaAjustes = true
                            }
                        }
                    }
                )) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(titulo)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Color.textoPrincipal)
                            if procesando {
                                ProgressView()
                                    .scaleEffect(0.7)
                                    .tint(.acentoPrincipalBrillante)
                            }
                        }
                        Text(descripcion)
                            .font(.caption2)
                            .foregroundStyle(Color.textoSecundario)
                    }
                }
                .tint(.acentoPrincipalBrillante)
                .disabled(procesando)
            }

            if gestor.estaDenegadoEnSistema {
                Button {
                    gestor.abrirAjustesSistema()
                } label: {
                    Label("Permiso bloqueado en iOS — Abrir Ajustes", systemImage: "gearshape.fill")
                        .font(.caption.bold())
                        .foregroundStyle(Color.amarilloOro)
                }
                .buttonStyle(.plain)
            }
        }
        .modifier(
            AlertasReactivacionPermiso(
                gestor: gestor,
                titulo: titulo,
                descripcion: descripcion,
                mostrarConfirmacionReactivar: $mostrarConfirmacionReactivar,
                mostrarAlertaAjustes: $mostrarAlertaAjustes
            )
        )
    }
}

/// Botón reutilizable para pantallas bloqueadas por permiso (Descargas y Enviar pantalla):
/// lanza el popup nativo de iOS si está sin determinar, pregunta de nuevo si se revocó en Perfil,
/// o abre Ajustes de iOS si fue bloqueado en el sistema.
struct BotonAccionPermiso<Gestor: GestorPermisoBase>: View {
    @ObservedObject var gestor: Gestor
    let tituloSolicitar: LocalizedStringKey
    var tituloAlerta: LocalizedStringKey = "Permiso de almacenamiento"
    var descripcionAlerta: LocalizedStringKey = "Permite consultar el espacio disponible del dispositivo y descargar contenido sin conexión."
    var compacto: Bool = false
    var alConceder: (() -> Void)? = nil

    @State private var procesando = false
    @State private var mostrarConfirmacionReactivar = false
    @State private var mostrarAlertaAjustes = false

    var body: some View {
        Group {
            if gestor.estaDenegadoEnSistema {
                Button {
                    gestor.abrirAjustesSistema()
                } label: {
                    if compacto {
                        Label("Permiso bloqueado en iOS — Abrir Ajustes", systemImage: "gearshape.fill")
                            .font(.caption.bold())
                            .foregroundStyle(Color.amarilloOro)
                    } else {
                        Label("Permiso bloqueado en iOS — Abrir Ajustes", systemImage: "gearshape.fill")
                            .font(.subheadline.bold())
                            .padding(.horizontal, 18)
                            .padding(.vertical, 10)
                            .background(Color.amarilloOro)
                            .foregroundStyle(.black)
                            .clipShape(Capsule())
                    }
                }
                .buttonStyle(.plain)
            } else {
                Button {
                    guard !procesando else { return }
                    Task {
                        procesando = true
                        defer { procesando = false }
                        let resultado = await gestor.verificarParaAccion()
                        switch resultado {
                        case .concedido:
                            alConceder?()
                        case .denegadoEnPopup:
                            break
                        case .desactivadoEnPerfil:
                            mostrarConfirmacionReactivar = true
                        case .bloqueadoEnSistema:
                            mostrarAlertaAjustes = true
                        }
                    }
                } label: {
                    HStack(spacing: 8) {
                        if procesando {
                            ProgressView()
                                .scaleEffect(0.8)
                                .tint(.white)
                        }
                        Label(tituloSolicitar, systemImage: "checkmark.shield.fill")
                    }
                    .font(compacto ? .caption.bold() : .subheadline.bold())
                    .padding(.horizontal, compacto ? 14 : 18)
                    .padding(.vertical, compacto ? 8 : 10)
                    .background(Color.acentoPrincipalBrillante)
                    .foregroundStyle(.white)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .disabled(procesando)
            }
        }
        .modifier(
            AlertasReactivacionPermiso(
                gestor: gestor,
                titulo: tituloAlerta,
                descripcion: descripcionAlerta,
                mostrarConfirmacionReactivar: $mostrarConfirmacionReactivar,
                mostrarAlertaAjustes: $mostrarAlertaAjustes,
                alConceder: alConceder
            )
        )
    }
}

/// Modificador reutilizable que adjunta las alertas de permiso de almacenamiento y notificaciones en pantallas de detalle.
struct AlertasPermisosDescarga: ViewModifier {
    @Binding var mostrarBloqueado: Bool
    @Binding var mostrarDesactivadoPerfil: Bool
    @Binding var mostrarNotificaciones: Bool
    let alActivarPerfil: () -> Void
    let alCancelarPermiso: () -> Void

    func body(content: Content) -> some View {
        content
            .alert("Permiso de almacenamiento", isPresented: $mostrarBloqueado) {
                Button("Abrir Ajustes") {
                    GestorPermisoAlmacenamiento.compartido.abrirAjustesSistema()
                }
                Button("Cancelar", role: .cancel) {
                    alCancelarPermiso()
                }
            } message: {
                Text("El permiso de almacenamiento multimedia está bloqueado en iOS. Ábrelo en Ajustes para poder consultar el espacio libre y descargar contenidos.")
            }
            .alert("Permiso de almacenamiento", isPresented: $mostrarDesactivadoPerfil) {
                Button("Permitir") {
                    alActivarPerfil()
                }
                Button("No permitir", role: .cancel) {
                    alCancelarPermiso()
                }
            } message: {
                Text("El permiso de almacenamiento está desactivado en tu Perfil. ¿Quieres activarlo ahora para descargar este contenido?")
            }
            .alert("Notificaciones de descargas", isPresented: $mostrarNotificaciones) {
                Button("Activar avisos") {
                    Task { await GestorNotificacionesDescargas.compartido.solicitarPermisoYActivar() }
                }
                Button("Ahora no", role: .cancel) {
                    GestorNotificacionesDescargas.compartido.marcarDialogoInicialMostrado()
                }
            } message: {
                Text("¿Quieres recibir una notificación cuando terminen tus descargas en Cineteca?")
            }
    }
}

extension View {
    /**
     * Adjunta de forma reutilizable las alertas de permiso de almacenamiento (Ajustes / Perfil) y notificaciones de descarga.
     */
    func alertasPermisosDescarga(
        mostrarBloqueado: Binding<Bool>,
        mostrarDesactivadoPerfil: Binding<Bool>,
        mostrarNotificaciones: Binding<Bool>,
        alActivarPerfil: @escaping () -> Void,
        alCancelarPermiso: @escaping () -> Void
    ) -> some View {
        modifier(
            AlertasPermisosDescarga(
                mostrarBloqueado: mostrarBloqueado,
                mostrarDesactivadoPerfil: mostrarDesactivadoPerfil,
                mostrarNotificaciones: mostrarNotificaciones,
                alActivarPerfil: alActivarPerfil,
                alCancelarPermiso: alCancelarPermiso
            )
        )
    }
}
