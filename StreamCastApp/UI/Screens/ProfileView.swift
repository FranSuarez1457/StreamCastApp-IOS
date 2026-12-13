import SwiftUI

struct ProfileView: View {
    @EnvironmentObject var router: AppRouter
    @EnvironmentObject var supabase: SupabaseClient
    @StateObject private var state = ProfileState.shared

    @State private var showRdDialog = false
    @State private var rdInput = ""
    @State private var showCreateList = false
    @State private var newListName = ""
    @State private var newListDesc = ""
    @State private var showImportList = false
    @State private var importCode = ""
    @State private var selectedList: UserListRecord? = nil
    @State private var selectedListItems: [MediaItem] = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Tarjeta de usuario
                HStack(spacing: 14) {
                    Image(systemName: "person.crop.circle.fill")
                        .font(.system(size: 52))
                        .foregroundStyle(Color.primaryAccentBright)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(supabase.currentUser?.name ?? "Usuario")
                            .font(.title3.bold())
                            .foregroundStyle(Color.textPrimary)
                        if let username = supabase.currentUser?.username {
                            Text("@\(username)")
                                .font(.caption)
                                .foregroundStyle(Color.primaryAccentGlow)
                        }
                        if let email = supabase.currentUser?.email {
                            Text(email)
                                .font(.caption2)
                                .foregroundStyle(Color.textSecondary)
                        }
                    }
                    Spacer()
                }
                .padding(16)
                .amethystCard(cornerRadius: 14)
                .padding(.horizontal, 16)

                // Accesos rápidos: Vistos y Descargas
                HStack(spacing: 12) {
                    Button {
                        router.navigate(to: .watchedList)
                    } label: {
                        Label("Vistos (\(state.watchedList.count))", systemImage: "checkmark.circle.fill")
                            .font(.subheadline.bold())
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .amethystCard(cornerRadius: 12)
                    }
                    .buttonStyle(.plain)

                    Button {
                        router.navigate(to: .downloads)
                    } label: {
                        Label("Descargas", systemImage: "arrow.down.circle.fill")
                            .font(.subheadline.bold())
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .amethystCard(cornerRadius: 12)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)

                // Tarjeta Real-Debrid
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Real-Debrid")
                            .font(.subheadline.bold())
                            .foregroundStyle(Color.textPrimary)
                        Text(supabase.realDebridKey?.isEmpty == false ? "Conectado y sincronizado" : "No configurado")
                            .font(.caption)
                            .foregroundStyle(supabase.realDebridKey?.isEmpty == false ? Color.accentTeal : Color.textSecondary)
                    }
                    Spacer()
                    Button("Configurar") {
                        rdInput = supabase.realDebridKey ?? ""
                        showRdDialog = true
                    }
                    .font(.caption.bold())
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Color.primaryAccent)
                    .foregroundStyle(.white)
                    .clipShape(Capsule())
                }
                .padding(14)
                .amethystCard(cornerRadius: 12)
                .padding(.horizontal, 16)

                // Mi Lista (Favoritos)
                MediaHorizontalRow(title: "Mi Lista", items: state.savedList) { item in
                    router.navigate(to: .mediaDetail(item))
                }

                // Listas personalizadas
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Mis Listas")
                            .font(.headline.bold())
                            .foregroundStyle(Color.textPrimary)
                        Spacer()
                        Button { showImportList = true } label: {
                            Image(systemName: "square.and.arrow.down")
                        }
                        Button { showCreateList = true } label: {
                            Image(systemName: "plus.circle.fill")
                        }
                    }
                    .padding(.horizontal, 16)

                    if state.userLists.isEmpty {
                        Text("Aún no tienes listas personalizadas.")
                            .font(.caption)
                            .foregroundStyle(Color.textSecondary)
                            .padding(.horizontal, 16)
                    } else {
                        ForEach(state.userLists) { list in
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(list.name)
                                        .font(.subheadline.bold())
                                        .foregroundStyle(Color.textPrimary)
                                    Text("Código: \(list.shareCode)")
                                        .font(.caption2)
                                        .foregroundStyle(Color.primaryAccentGlow)
                                }
                                Spacer()
                                Button {
                                    Task {
                                        selectedList = list
                                        selectedListItems = (try? await supabase.getListItems(listId: list.id)) ?? []
                                    }
                                } label: {
                                    Text("Abrir")
                                        .font(.caption.bold())
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .background(Color.darkCardElevated)
                                        .clipShape(Capsule())
                                }
                            }
                            .padding(12)
                            .amethystCard(cornerRadius: 12)
                            .padding(.horizontal, 16)
                        }
                    }
                }

                // Cerrar sesión
                Button(role: .destructive) {
                    supabase.logout()
                } label: {
                    Text("Cerrar sesión")
                        .font(.subheadline.bold())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .amethystCard(cornerRadius: 12)
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
            }
            .padding(.vertical, 16)
        }
        .background(Color.darkBackground)
        .navigationTitle("Perfil")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await state.loadAll()
        }
        .alert("API Key de Real-Debrid", isPresented: $showRdDialog) {
            TextField("Pega tu token aquí", text: $rdInput)
            Button("Guardar") {
                Task { try? await supabase.saveRealDebridKey(rdInput) }
            }
            Button("Cancelar", role: .cancel) {}
        }
        .alert("Nueva Lista", isPresented: $showCreateList) {
            TextField("Nombre", text: $newListName)
            TextField("Descripción", text: $newListDesc)
            Button("Crear") {
                let name = newListName.trimmingCharacters(in: .whitespaces)
                guard !name.isEmpty else { return }
                Task {
                    if let created = try? await supabase.createUserList(name: name, description: newListDesc) {
                        state.userLists.append(created)
                        newListName = ""
                        newListDesc = ""
                    }
                }
            }
            Button("Cancelar", role: .cancel) {}
        }
        .alert("Importar Lista por Código", isPresented: $showImportList) {
            TextField("Código (ej. LST-1A2B3C)", text: $importCode)
            Button("Buscar") {
                Task {
                    if let found = try? await supabase.getSharedList(codeOrId: importCode) {
                        selectedList = found
                        selectedListItems = (try? await supabase.getListItems(listId: found.id)) ?? []
                    }
                }
            }
            Button("Cancelar", role: .cancel) {}
        }
        .sheet(item: $selectedList) { list in
            NavigationStack {
                List {
                    ForEach(selectedListItems) { item in
                        Button {
                            selectedList = nil
                            router.navigate(to: .mediaDetail(item))
                        } label: {
                            Text(item.title).foregroundStyle(Color.textPrimary)
                        }
                        .listRowBackground(Color.darkCard)
                    }
                }
                .scrollContentBackground(.hidden)
                .background(Color.darkBackground)
                .navigationTitle(list.name)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Cerrar") { selectedList = nil }
                    }
                }
            }
        }
    }
}
