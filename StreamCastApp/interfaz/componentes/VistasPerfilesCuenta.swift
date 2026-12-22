import SwiftUI

private let coloresAvatarPerfilCuenta: [String] = [
    "#8B5CF6", "#E50914", "#0EA5E9", "#10B981", "#F59E0B", "#EC4899"
]

func colorDesdeHexPerfil(_ hex: String) -> Color {
    let limpio = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
    var int: UInt64 = 0
    Scanner(string: limpio).scanHexInt64(&int)
    guard limpio.count == 6 else { return Color.acentoPrincipalBrillante }
    let r = Double((int >> 16) & 0xFF) / 255.0
    let g = Double((int >> 8) & 0xFF) / 255.0
    let b = Double(int & 0xFF) / 255.0
    return Color(red: r, green: g, blue: b)
}

/// Tarjeta mostrada en Perfil para ver el perfil activo, cambiarlo y gestionar perfiles.
struct TarjetaPerfilActivoCuenta: View {
    let perfilActivo: PerfilCuenta?
    let nombreRespaldo: String
    let alCambiarPerfil: () -> Void
    let alGestionarPerfiles: () -> Void

    private var nombreVisible: String {
        perfilActivo?.nombre ?? nombreRespaldo
    }

    private var colorAvatar: Color {
        colorDesdeHexPerfil(perfilActivo?.colorAvatar ?? "#8B5CF6")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                ZStack {
                    Circle().fill(colorAvatar)
                    Text(String(nombreVisible.prefix(1)).uppercased())
                        .font(.title3.bold())
                        .foregroundStyle(.white)
                }
                .frame(width: 46, height: 46)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Perfil activo")
                        .font(.caption2)
                        .foregroundStyle(Color.textoSecundario)
                    HStack(spacing: 6) {
                        Text(nombreVisible)
                            .font(.headline.bold())
                            .foregroundStyle(Color.textoPrincipal)
                        if perfilActivo?.esInfantil == true {
                            Text("KIDS")
                                .font(.caption2.bold())
                                .foregroundStyle(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.acentoPrincipalBrillante)
                                .clipShape(RoundedRectangle(cornerRadius: 4))
                        }
                    }
                }
                Spacer()
            }

            HStack(spacing: 10) {
                Button(action: alCambiarPerfil) {
                    Text("Cambiar perfil")
                        .font(.caption.bold())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(Color.acentoPrincipalBrillante)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                Button(action: alGestionarPerfiles) {
                    Text("Gestionar")
                        .font(.caption.bold())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .foregroundStyle(Color.textoPrincipal)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(Color.white.opacity(0.2), lineWidth: 1)
                        )
                }
            }
        }
        .padding(14)
        .tarjetaAmatista(radioEsquina: 14)
    }
}

/// Pantalla completa 100% opaca estilo Netflix / HBO Max: "¿Quién está viendo?"
struct PantallaSelectorPerfilCuenta: View {
    let perfiles: [PerfilCuenta]
    let idPerfilActivo: String?
    let alSeleccionar: (PerfilCuenta) -> Void
    let alGestionar: () -> Void
    var permitirCerrar: Bool = true
    let alCerrar: () -> Void

    private let columnas = [GridItem(.adaptive(minimum: 112), spacing: 24)]

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.10, green: 0.06, blue: 0.20), Color.fondoOscuro, Color(red: 0.03, green: 0.03, blue: 0.04)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 28) {
                Image("app_logo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 56, height: 56)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                Text("¿Quién está viendo?")
                    .font(.largeTitle.bold())
                    .foregroundStyle(.white)

                ScrollView {
                    LazyVGrid(columns: columnas, spacing: 24) {
                        ForEach(perfiles) { perfil in
                            let activo = perfil.id == idPerfilActivo
                            Button {
                                alSeleccionar(perfil)
                            } label: {
                                VStack(spacing: 10) {
                                    ZStack {
                                        Circle().fill(colorDesdeHexPerfil(perfil.colorAvatar))
                                        Text(String(perfil.nombre.prefix(1)).uppercased())
                                            .font(.system(size: 36, weight: .bold))
                                            .foregroundStyle(.white)
                                    }
                                    .frame(width: 92, height: 92)
                                    .overlay(
                                        Circle()
                                            .stroke(activo ? Color.white : Color.white.opacity(0.2), lineWidth: activo ? 3 : 2)
                                    )

                                    Text(perfil.nombre)
                                        .font(.headline)
                                        .foregroundStyle(.white)
                                        .lineLimit(1)

                                    if perfil.esInfantil {
                                        Text("KIDS")
                                            .font(.caption2.bold())
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(Color.acentoPrincipalBrillante)
                                            .clipShape(RoundedRectangle(cornerRadius: 4))
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 32)
                }
                .frame(maxHeight: 360)

                HStack(spacing: 16) {
                    Button(action: alGestionar) {
                        Text("Gestionar perfiles")
                            .font(.subheadline.bold())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 22)
                            .padding(.vertical, 12)
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(Color.white.opacity(0.35), lineWidth: 1)
                            )
                    }
                    if permitirCerrar {
                        Button("Cancelar", action: alCerrar)
                            .font(.subheadline)
                            .foregroundStyle(Color.textoSecundario)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 12)
                    }
                }
            }
            .padding(.vertical, 48)
        }
    }
}

/// Hoja de gestión CRUD de perfiles de la cuenta.
struct HojaGestionarPerfilesCuenta: View {
    @Environment(\.dismiss) private var cerrar
    @EnvironmentObject var supabase: ClienteSupabase

    @State private var perfilEnEdicion: PerfilCuenta? = nil
    @State private var mostrarFormularioNuevo = false
    @State private var errorTexto: String? = nil

    var body: some View {
        NavigationStack {
            List {
                ForEach(supabase.perfilesCuenta) { perfil in
                    HStack(spacing: 12) {
                        ZStack {
                            Circle().fill(colorDesdeHexPerfil(perfil.colorAvatar))
                            Text(String(perfil.nombre.prefix(1)).uppercased())
                                .font(.headline.bold())
                                .foregroundStyle(.white)
                        }
                        .frame(width: 40, height: 40)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(perfil.nombre)
                                .font(.body.bold())
                            if perfil.esInfantil {
                                Text("Perfil infantil")
                                    .font(.caption)
                                    .foregroundStyle(Color.acentoPrincipalResplandor)
                            }
                        }
                        Spacer()
                        Button {
                            perfilEnEdicion = perfil
                        } label: {
                            Image(systemName: "pencil")
                        }
                        .buttonStyle(.borderless)

                        if supabase.perfilesCuenta.count > 1 {
                            Button(role: .destructive) {
                                Task {
                                    do {
                                        try await supabase.eliminarPerfilCuenta(idPerfil: perfil.id)
                                    } catch {
                                        errorTexto = error.localizedDescription
                                    }
                                }
                            } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                }

                Button {
                    mostrarFormularioNuevo = true
                } label: {
                    Label("Crear perfil", systemImage: "plus.circle.fill")
                        .foregroundStyle(Color.acentoPrincipalBrillante)
                }

                if let errorTexto {
                    Text(errorTexto)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
            .navigationTitle("Gestionar perfiles")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Listo") { cerrar() }
                }
            }
            .sheet(isPresented: $mostrarFormularioNuevo) {
                HojaFormularioPerfilCuenta(perfilInicial: nil) { nombre, color, infantil in
                    try await supabase.crearPerfilCuenta(nombre: nombre, colorAvatar: color, esInfantil: infantil)
                }
            }
            .sheet(item: $perfilEnEdicion) { perfil in
                HojaFormularioPerfilCuenta(perfilInicial: perfil) { nombre, color, infantil in
                    try await supabase.actualizarPerfilCuenta(idPerfil: perfil.id, nombre: nombre, colorAvatar: color, esInfantil: infantil)
                }
            }
        }
    }
}

private struct HojaFormularioPerfilCuenta: View {
    @Environment(\.dismiss) private var cerrar
    let perfilInicial: PerfilCuenta?
    let alGuardar: (String, String, Bool) async throws -> Void

    @State private var nombre: String = ""
    @State private var colorSeleccionado: String = coloresAvatarPerfilCuenta[0]
    @State private var esInfantil: Bool = false
    @State private var guardando = false
    @State private var errorTexto: String? = nil

    var body: some View {
        NavigationStack {
            Form {
                Section("Nombre") {
                    TextField("Nombre del perfil", text: $nombre)
                }
                Section("Color del avatar") {
                    HStack(spacing: 14) {
                        ForEach(coloresAvatarPerfilCuenta, id: \.self) { hex in
                            Circle()
                                .fill(colorDesdeHexPerfil(hex))
                                .frame(width: 34, height: 34)
                                .overlay(
                                    Circle()
                                        .stroke(Color.white, lineWidth: colorSeleccionado == hex ? 3 : 0)
                                )
                                .onTapGesture { colorSeleccionado = hex }
                        }
                    }
                    .padding(.vertical, 6)
                }
                Section {
                    Toggle("Perfil infantil (KIDS)", isOn: $esInfantil)
                }
                if let errorTexto {
                    Text(errorTexto)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
            .navigationTitle(perfilInicial == nil ? "Crear perfil" : "Editar perfil")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { cerrar() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") {
                        let limpio = nombre.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !limpio.isEmpty, !guardando else { return }
                        guardando = true
                        Task {
                            do {
                                try await alGuardar(limpio, colorSeleccionado, esInfantil)
                                cerrar()
                            } catch {
                                errorTexto = error.localizedDescription
                            }
                            guardando = false
                        }
                    }
                    .disabled(nombre.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || guardando)
                }
            }
            .onAppear {
                if let perfilInicial {
                    nombre = perfilInicial.nombre
                    colorSeleccionado = perfilInicial.colorAvatar
                    esInfantil = perfilInicial.esInfantil
                }
            }
        }
    }
}
