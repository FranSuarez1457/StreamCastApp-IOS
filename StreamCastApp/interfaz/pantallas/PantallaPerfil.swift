import SwiftUI
import UIKit

/// Pantalla de perfil de cuenta con acceso a Vistos, Descargas, Real-Debrid, Notificaciones, Mi Lista, listas personalizadas y cierre de sesión.
struct PantallaPerfil: View {
    @EnvironmentObject var enrutador: EnrutadorApp
    @EnvironmentObject var supabase: ClienteSupabase
    @Environment(\.scenePhase) private var faseEscena
    @ObservedObject private var estado = EstadoPerfil.compartido
    @ObservedObject private var notificaciones = GestorNotificacionesDescargas.compartido
    @ObservedObject private var gestorDescargas = GestorDescargas.compartido
    @ObservedObject private var gestorIdioma = GestorIdioma.compartido
    @ObservedObject private var permisoAlmacenamiento = GestorPermisoAlmacenamiento.compartido
    @ObservedObject private var permisoRedLocal = GestorPermisoRedLocal.compartido

    @State private var mostrarDialogoRd = false
    @State private var entradaRd = ""
    @State private var mostrarSelectorPerfiles = false
    @State private var mostrarGestionPerfiles = false
    @State private var mostrarCrearLista = false
    @State private var nombreNuevaLista = ""
    @State private var descripcionNuevaLista = ""
    @State private var mostrarImportarLista = false
    @State private var codigoImportacion = ""
    @State private var listaSeleccionada: RegistroListaUsuario? = nil
    @State private var elementosListaSeleccionada: [ElementoMultimedia] = []
    @State private var favoritoAEliminar: ElementoMultimedia? = nil
    @State private var listaAEliminar: RegistroListaUsuario? = nil
    @State private var avisoCodigoCopiado: String? = nil

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Tarjeta de usuario
                HStack(spacing: 14) {
                    Image(systemName: "person.crop.circle.fill")
                        .font(.system(size: 52))
                        .foregroundStyle(Color.acentoPrincipalBrillante)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(supabase.usuarioActual?.nombre ?? "Usuario")
                            .font(.title3.bold())
                            .foregroundStyle(Color.textoPrincipal)
                        if let nombreUsuario = supabase.usuarioActual?.nombreUsuario {
                            Text("@\(nombreUsuario)")
                                .font(.caption)
                                .foregroundStyle(Color.acentoPrincipalResplandor)
                        }
                        if let correo = supabase.usuarioActual?.correo {
                            Text(correo)
                                .font(.caption2)
                                .foregroundStyle(Color.textoSecundario)
                        }
                    }
                    Spacer()
                }
                .padding(16)
                .tarjetaAmatista(radioEsquina: 14)
                .padding(.horizontal, 16)

                // Perfil activo y gestión de perfiles
                TarjetaPerfilActivoCuenta(
                    perfilActivo: supabase.perfilActivo,
                    nombreRespaldo: supabase.usuarioActual?.nombre ?? "Usuario",
                    alCambiarPerfil: { mostrarSelectorPerfiles = true },
                    alGestionarPerfiles: { mostrarGestionPerfiles = true }
                )
                .padding(.horizontal, 16)

                // Accesos rápidos: Vistos y Descargas
                HStack(spacing: 12) {
                    Button {
                        enrutador.navegar(a: .listaVistos)
                    } label: {
                        Label(gestorIdioma.texto("vistos_contador_formato", Int64(estado.listaVistos.count)), systemImage: "checkmark.circle.fill")
                            .font(.subheadline.bold())
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .tarjetaAmatista(radioEsquina: 12)
                    }
                    .buttonStyle(.plain)

                    Button {
                        enrutador.navegar(a: .descargas)
                    } label: {
                        Label("Descargas", systemImage: "arrow.down.circle.fill")
                            .font(.subheadline.bold())
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .tarjetaAmatista(radioEsquina: 12)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)

                // Tarjeta Real-Debrid
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Real-Debrid")
                            .font(.subheadline.bold())
                            .foregroundStyle(Color.textoPrincipal)
                        Text(supabase.claveRealDebrid?.isEmpty == false ? "Conectado y sincronizado" : "No configurado")
                            .font(.caption)
                            .foregroundStyle(supabase.claveRealDebrid?.isEmpty == false ? Color.acentoTurquesa : Color.textoSecundario)
                    }
                    Spacer()
                    Button("Configurar") {
                        entradaRd = supabase.claveRealDebrid ?? ""
                        mostrarDialogoRd = true
                    }
                    .font(.caption.bold())
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Color.acentoPrincipal)
                    .foregroundStyle(.white)
                    .clipShape(Capsule())
                }
                .padding(14)
                .tarjetaAmatista(radioEsquina: 12)
                .padding(.horizontal, 16)

                // Tarjeta de Idioma de la aplicación (Español / English / Sistema)
                VStack(alignment: .leading, spacing: 10) {
                    Text("Idioma de la aplicación")
                        .font(.subheadline.bold())
                        .foregroundStyle(Color.textoPrincipal)

                    Text("Cambia el idioma de la interfaz, los formatos y el catálogo de TMDB.")
                        .font(.caption2)
                        .foregroundStyle(Color.textoSecundario)

                    Picker("Idioma", selection: $gestorIdioma.idiomaSeleccionado) {
                        ForEach(IdiomaApp.allCases) { opcion in
                            Text(LocalizedStringKey(opcion.claveNombreVisible)).tag(opcion)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: gestorIdioma.idiomaSeleccionado) { _ in
                        Task {
                            EstadoInicio.compartido.haCargado = false
                            await EstadoInicio.compartido.cargarSiEsNecesario(forzar: true)
                            await EstadoPerfil.compartido.cargarTodo()
                            await EstadoCatalogo.peliculas.cargar(reiniciar: true)
                            await EstadoCatalogo.series.cargar(reiniciar: true)
                        }
                    }
                }
                .padding(14)
                .tarjetaAmatista(radioEsquina: 12)
                .padding(.horizontal, 16)

                // Tarjeta de Permisos y Descargas (Almacenamiento, Notificaciones, Red Local y Descarga inteligente)
                VStack(alignment: .leading, spacing: 12) {
                    Text("Permisos y Descargas")
                        .font(.subheadline.bold())
                        .foregroundStyle(Color.textoPrincipal)

                    FilaPermisoSistema(
                        gestor: permisoAlmacenamiento,
                        titulo: "Permiso de almacenamiento",
                        descripcion: "Permite consultar el espacio disponible del dispositivo y descargar contenido sin conexión."
                    )

                    Divider().overlay(Color.white.opacity(0.08))

                    FilaPermisoSistema(
                        gestor: notificaciones,
                        titulo: "Avisar al completar descarga",
                        descripcion: "Recibe una notificación local cuando un vídeo esté listo sin conexión."
                    )

                    Divider().overlay(Color.white.opacity(0.08))

                    FilaPermisoSistema(
                        gestor: permisoRedLocal,
                        titulo: "Acceso a red local",
                        descripcion: "Permite descubrir y enviar pantalla a dispositivos Google Cast y AirPlay en tu Wi-Fi."
                    )

                    Divider().overlay(Color.white.opacity(0.08))

                    Toggle(isOn: $gestorDescargas.autoEliminarAlCompletar) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Descarga inteligente")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Color.textoPrincipal)
                            Text("Borra automáticamente el archivo descargado al terminar de verlo.")
                                .font(.caption2)
                                .foregroundStyle(Color.textoSecundario)
                        }
                    }
                    .tint(.acentoPrincipalBrillante)
                }
                .padding(14)
                .tarjetaAmatista(radioEsquina: 12)
                .padding(.horizontal, 16)

                // Mi Lista (Favoritos) con opción de eliminar elementos
                if !estado.listaGuardados.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Mi Lista")
                            .font(.headline.bold())
                            .foregroundStyle(Color.textoPrincipal)
                            .padding(.horizontal, 16)

                        ScrollView(.horizontal, showsIndicators: false) {
                            LazyHStack(spacing: 12) {
                                ForEach(estado.listaGuardados, id: \.claveIdentidadUnica) { elemento in
                                    ZStack(alignment: .topLeading) {
                                        TarjetaPosterMultimedia(elemento: elemento) {
                                            enrutador.navegar(a: .detalleMultimedia(elemento))
                                        }
                                        .contextMenu {
                                            Button(role: .destructive) {
                                                favoritoAEliminar = elemento
                                            } label: {
                                                Label("Quitar de Mi Lista", systemImage: "trash")
                                            }
                                        }

                                        Button {
                                            favoritoAEliminar = elemento
                                        } label: {
                                            Image(systemName: "xmark.circle.fill")
                                                .font(.system(size: 21))
                                                .foregroundStyle(.white, Color.black.opacity(0.75))
                                        }
                                        .buttonStyle(.plain)
                                        .padding(6)
                                        .accessibilityLabel(gestorIdioma.texto("quitar_de_mi_lista_formato", elemento.titulo))
                                    }
                                }
                            }
                            .padding(.horizontal, 16)
                        }
                    }
                }

                // Listas personalizadas
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Mis Listas")
                            .font(.headline.bold())
                            .foregroundStyle(Color.textoPrincipal)
                        Spacer()
                        Button { mostrarImportarLista = true } label: {
                            Image(systemName: "square.and.arrow.down")
                        }
                        .accessibilityLabel(LocalizedStringKey("Importar Lista por Código"))
                        Button { mostrarCrearLista = true } label: {
                            Image(systemName: "plus.circle.fill")
                        }
                        .accessibilityLabel(LocalizedStringKey("Nueva Lista"))
                    }
                    .padding(.horizontal, 16)

                    if let avisoCodigoCopiado {
                        Text(avisoCodigoCopiado)
                            .font(.caption)
                            .foregroundStyle(Color.acentoTurquesa)
                            .padding(.horizontal, 16)
                    }

                    if estado.listasUsuario.isEmpty {
                        Text("Aún no tienes listas personalizadas.")
                            .font(.caption)
                            .foregroundStyle(Color.textoSecundario)
                            .padding(.horizontal, 16)
                    } else {
                        ForEach(estado.listasUsuario) { lista in
                            HStack(spacing: 10) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(lista.nombre)
                                        .font(.subheadline.bold())
                                        .foregroundStyle(Color.textoPrincipal)
                                    HStack(spacing: 8) {
                                        Text(gestorIdioma.texto("titulos_cantidad_plural", Int64(lista.cantidadElementos)))
                                            .font(.caption2)
                                            .foregroundStyle(Color.textoSecundario)
                                        if !lista.codigoCompartir.isEmpty {
                                            Text("• \(lista.codigoCompartir)")
                                                .font(.caption2)
                                                .foregroundStyle(Color.acentoPrincipalResplandor)
                                        }
                                    }
                                }
                                Spacer()
                                if !lista.codigoCompartir.isEmpty {
                                    Button {
                                        copiarCodigoCompartir(lista.codigoCompartir)
                                    } label: {
                                        Image(systemName: "doc.on.doc")
                                            .font(.caption)
                                            .foregroundStyle(Color.textoSecundario)
                                            .padding(8)
                                            .background(Color.tarjetaOscuraElevada)
                                            .clipShape(Circle())
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(gestorIdioma.texto("copiar_codigo_formato", lista.codigoCompartir))
                                }
                                Button {
                                    Task {
                                        listaSeleccionada = lista
                                        elementosListaSeleccionada = (try? await ContenedorDependencias.compartido.obtenerElementosLista.ejecutar(idLista: lista.id)) ?? []
                                    }
                                } label: {
                                    Text("Abrir")
                                        .font(.caption.bold())
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .background(Color.tarjetaOscuraElevada)
                                        .clipShape(Capsule())
                                }
                                if puedeEditarLista(lista) {
                                    Button(role: .destructive) {
                                        listaAEliminar = lista
                                    } label: {
                                        Image(systemName: "trash")
                                            .font(.caption)
                                            .foregroundStyle(Color.acentoSecundario)
                                            .padding(8)
                                            .background(Color.tarjetaOscuraElevada)
                                            .clipShape(Circle())
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("Eliminar lista \(lista.nombre)")
                                }
                            }
                            .padding(12)
                            .tarjetaAmatista(radioEsquina: 12)
                            .padding(.horizontal, 16)
                        }
                    }
                }

                // Cerrar sesión
                Button(role: .destructive) {
                    supabase.cerrarSesion()
                } label: {
                    Text("Cerrar sesión")
                        .font(.subheadline.bold())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .tarjetaAmatista(radioEsquina: 12)
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
            }
            .padding(.vertical, 16)
        }
        .background(Color.fondoOscuro)
        .refreshable {
            await estado.cargarTodo()
            await GestorPermisoBase.actualizarTodos()
        }
        .navigationTitle("Perfil")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await estado.cargarTodo()
            await GestorPermisoBase.actualizarTodos()
        }
        .onAppear {
            Task {
                await estado.cargarTodo()
                await GestorPermisoBase.actualizarTodos()
            }
        }
        .onChange(of: faseEscena) { fase in
            if fase == .active {
                Task {
                    await estado.cargarTodo()
                    await GestorPermisoBase.actualizarTodos()
                }
            }
        }
        .alert("Quitar de Mi Lista", isPresented: Binding(
            get: { favoritoAEliminar != nil },
            set: { if !$0 { favoritoAEliminar = nil } }
        )) {
            Button("Quitar", role: .destructive) {
                if let elemento = favoritoAEliminar {
                    Task { await quitarDeMiLista(elemento) }
                }
            }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text(gestorIdioma.texto("confirmar_quitar_mi_lista", favoritoAEliminar?.titulo ?? ""))
        }
        .alert("Eliminar lista", isPresented: Binding(
            get: { listaAEliminar != nil },
            set: { if !$0 { listaAEliminar = nil } }
        )) {
            Button("Eliminar", role: .destructive) {
                if let lista = listaAEliminar {
                    Task { await eliminarListaPersonalizada(lista) }
                }
            }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text(gestorIdioma.texto("confirmar_eliminar_lista", listaAEliminar?.nombre ?? ""))
        }
        .alert("API Key de Real-Debrid", isPresented: $mostrarDialogoRd) {
            TextField("Pega tu token aquí", text: $entradaRd)
            Button("Guardar") {
                Task { try? await supabase.guardarClaveRealDebrid(entradaRd) }
            }
            Button("Cancelar", role: .cancel) {}
        }
        .fullScreenCover(isPresented: $mostrarSelectorPerfiles) {
            PantallaSelectorPerfilCuenta(
                perfiles: supabase.perfilesCuenta,
                idPerfilActivo: supabase.perfilActivo?.id,
                alSeleccionar: { perfil in
                    supabase.seleccionarPerfilActivo(perfil)
                    mostrarSelectorPerfiles = false
                },
                alGestionar: {
                    mostrarSelectorPerfiles = false
                    mostrarGestionPerfiles = true
                },
                alCerrar: { mostrarSelectorPerfiles = false }
            )
        }
        .sheet(isPresented: $mostrarGestionPerfiles) {
            HojaGestionarPerfilesCuenta()
                .environmentObject(supabase)
        }
        .alert("Nueva Lista", isPresented: $mostrarCrearLista) {
            TextField("Nombre", text: $nombreNuevaLista)
            TextField("Descripción", text: $descripcionNuevaLista)
            Button("Crear") {
                let nombre = nombreNuevaLista.trimmingCharacters(in: .whitespaces)
                guard !nombre.isEmpty else { return }
                Task {
                    if let creada = try? await supabase.crearListaUsuario(nombre: nombre, descripcion: descripcionNuevaLista) {
                        estado.listasUsuario.append(creada)
                        nombreNuevaLista = ""
                        descripcionNuevaLista = ""
                    }
                }
            }
            Button("Cancelar", role: .cancel) {}
        }
        .alert("Importar Lista por Código", isPresented: $mostrarImportarLista) {
            TextField("Código (ej. LST-1A2B3C)", text: $codigoImportacion)
            Button("Buscar") {
                Task {
                    if let encontrada = try? await supabase.obtenerListaCompartida(codigoOId: codigoImportacion) {
                        listaSeleccionada = encontrada
                        elementosListaSeleccionada = (try? await ContenedorDependencias.compartido.obtenerElementosLista.ejecutar(idLista: encontrada.id)) ?? []
                    }
                }
            }
            Button("Cancelar", role: .cancel) {}
        }
        .sheet(item: $listaSeleccionada) { lista in
            HojaDetalleListaPersonalizada(
                lista: lista,
                elementos: elementosListaSeleccionada,
                puedeEditar: puedeEditarLista(lista),
                alSeleccionarElemento: { elemento in
                    listaSeleccionada = nil
                    enrutador.navegar(a: .detalleMultimedia(elemento))
                },
                alEliminarElemento: { elemento in
                    Task { await quitarDeListaPersonalizada(lista: lista, elemento: elemento) }
                },
                alCerrar: { listaSeleccionada = nil }
            )
        }
    }

    /**
     * Comprueba si la lista personalizada pertenece al usuario actual y puede editarse.
     *
     * @param lista Registro RegistroListaUsuario de la lista abierta.
     * @return true si el usuario actual es propietario de la lista; false si es una lista ajena importada.
     */
    private func puedeEditarLista(_ lista: RegistroListaUsuario) -> Bool {
        lista.idUsuario.isEmpty || lista.idUsuario == supabase.idUsuario
    }

    /**
     * Elimina una película o serie de "Mi Lista" (favoritos) tanto en Supabase como en el estado local de la interfaz.
     *
     * @param elemento Elemento ElementoMultimedia que se desea retirar de "Mi Lista".
     */
    private func quitarDeMiLista(_ elemento: ElementoMultimedia) async {
        withAnimation {
            estado.listaGuardados.removeAll { $0.coincideCon(elemento) }
        }
        do {
            try await supabase.eliminarFavorito(idMedio: elemento.claveRemota, titulo: elemento.titulo)
        } catch {
            await estado.cargarTodo()
        }
    }

    /**
     * Copia el código compartible de una lista personalizada al portapapeles y muestra confirmación breve en pantalla.
     *
     * @param codigo Código compartible (por ejemplo, "LST-1A2B3C") a copiar.
     */
    private func copiarCodigoCompartir(_ codigo: String) {
        UIPasteboard.general.string = codigo
        let mensaje = gestorIdioma.texto("codigo_copiado_formato", codigo)
        avisoCodigoCopiado = mensaje
        Task {
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            if avisoCodigoCopiado == mensaje {
                avisoCodigoCopiado = nil
            }
        }
    }

    /**
     * Elimina permanentemente una lista personalizada propia tanto en Supabase como en el estado local de la interfaz.
     *
     * @param lista Registro RegistroListaUsuario de la lista a eliminar.
     */
    private func eliminarListaPersonalizada(_ lista: RegistroListaUsuario) async {
        withAnimation {
            estado.listasUsuario.removeAll { $0.id == lista.id }
        }
        do {
            try await supabase.eliminarListaUsuario(idLista: lista.id)
        } catch {
            await estado.cargarTodo()
        }
    }

    /**
     * Elimina una película o serie de una lista personalizada en Supabase y actualiza inmediatamente el listado mostrado.
     *
     * @param lista Lista personalizada RegistroListaUsuario de la que se elimina el contenido.
     * @param elemento Elemento ElementoMultimedia a retirar de dicha lista.
     */
    private func quitarDeListaPersonalizada(lista: RegistroListaUsuario, elemento: ElementoMultimedia) async {
        withAnimation {
            elementosListaSeleccionada.removeAll { $0.coincideCon(elemento) }
        }
        do {
            try await supabase.eliminarMedioDeLista(idLista: lista.id, idMedio: elemento.claveRemota)
            await estado.cargarTodo()
        } catch {
            elementosListaSeleccionada = (try? await ContenedorDependencias.compartido.obtenerElementosLista.ejecutar(idLista: lista.id)) ?? elementosListaSeleccionada
        }
    }
}
