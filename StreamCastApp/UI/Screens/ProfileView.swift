import SwiftUI

struct ProfileView: View {
    @EnvironmentObject var router: AppRouter
    @EnvironmentObject var supabase: SupabaseClient
    @Environment(\.scenePhase) private var scenePhase
    @ObservedObject private var state = ProfileState.shared

    @State private var showRdDialog = false
    @State private var rdInput = ""
    @State private var showCreateList = false
    @State private var newListName = ""
    @State private var newListDesc = ""
    @State private var showImportList = false
    @State private var importCode = ""
    @State private var selectedList: UserListRecord? = nil
    @State private var selectedListItems: [MediaItem] = []
    @State private var favoriteToRemove: MediaItem? = nil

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

                // Mi Lista (Favoritos) con opción de eliminar elementos
                if !state.savedList.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Mi Lista")
                            .font(.headline.bold())
                            .foregroundStyle(Color.textPrimary)
                            .padding(.horizontal, 16)

                        ScrollView(.horizontal, showsIndicators: false) {
                            LazyHStack(spacing: 12) {
                                ForEach(state.savedList, id: \.uniqueIdentityKey) { item in
                                    ZStack(alignment: .topLeading) {
                                        MediaPosterItem(item: item) {
                                            router.navigate(to: .mediaDetail(item))
                                        }
                                        .contextMenu {
                                            Button(role: .destructive) {
                                                favoriteToRemove = item
                                            } label: {
                                                Label("Quitar de Mi Lista", systemImage: "trash")
                                            }
                                        }

                                        Button {
                                            favoriteToRemove = item
                                        } label: {
                                            Image(systemName: "xmark.circle.fill")
                                                .font(.system(size: 21))
                                                .foregroundStyle(.white, Color.black.opacity(0.75))
                                        }
                                        .buttonStyle(.plain)
                                        .padding(6)
                                        .accessibilityLabel("Quitar \(item.title) de Mi Lista")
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
        .refreshable {
            await state.loadAll()
        }
        .navigationTitle("Perfil")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await state.loadAll()
        }
        .onAppear {
            Task { await state.loadAll() }
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                Task { await state.loadAll() }
            }
        }
        .alert("Quitar de Mi Lista", isPresented: Binding(
            get: { favoriteToRemove != nil },
            set: { if !$0 { favoriteToRemove = nil } }
        )) {
            Button("Quitar", role: .destructive) {
                if let item = favoriteToRemove {
                    Task { await removeFromMyList(item) }
                }
            }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("¿Quieres eliminar \"\(favoriteToRemove?.title ?? "")\" de Mi Lista?")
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
                Group {
                    if selectedListItems.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "film.stack")
                                .font(.system(size: 40))
                                .foregroundStyle(Color.primaryAccentGlow)
                            Text("Esta lista no tiene películas ni series todavía.")
                                .font(.subheadline)
                                .foregroundStyle(Color.textSecondary)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 24)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        List {
                            ForEach(selectedListItems, id: \.uniqueIdentityKey) { item in
                                HStack(spacing: 12) {
                                    Button {
                                        selectedList = nil
                                        router.navigate(to: .mediaDetail(item))
                                    } label: {
                                        HStack(spacing: 12) {
                                            AsyncImage(url: URL(string: item.posterUrl ?? "")) { phase in
                                                switch phase {
                                                case .success(let img): img.resizable().scaledToFill()
                                                default: Rectangle().fill(Color.darkCardElevated)
                                                }
                                            }
                                            .frame(width: 44, height: 64)
                                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                                            .allowsHitTesting(false)

                                            VStack(alignment: .leading, spacing: 4) {
                                                Text(item.title)
                                                    .font(.subheadline.bold())
                                                    .foregroundStyle(Color.textPrimary)
                                                    .lineLimit(2)

                                                HStack(spacing: 8) {
                                                    if let year = item.year, !year.isEmpty {
                                                        Text(year)
                                                            .font(.caption2)
                                                            .foregroundStyle(Color.textSecondary)
                                                    }
                                                    if let rating = item.rating, !rating.isEmpty {
                                                        Text("★ \(rating)")
                                                            .font(.caption2.bold())
                                                            .foregroundStyle(Color.goldYellow)
                                                    }
                                                }
                                            }
                                            Spacer(minLength: 0)
                                        }
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)

                                    if canEditList(list) {
                                        Button(role: .destructive) {
                                            Task { await removeFromCustomList(list: list, item: item) }
                                        } label: {
                                            Image(systemName: "trash")
                                                .font(.subheadline)
                                                .foregroundStyle(Color.secondaryAccent)
                                                .padding(8)
                                                .contentShape(Rectangle())
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityLabel("Quitar \(item.title) de \(list.name)")
                                    }
                                }
                                .listRowBackground(Color.darkCard)
                                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                    if canEditList(list) {
                                        Button(role: .destructive) {
                                            Task { await removeFromCustomList(list: list, item: item) }
                                        } label: {
                                            Label("Eliminar", systemImage: "trash")
                                        }
                                    }
                                }
                                .contextMenu {
                                    if canEditList(list) {
                                        Button(role: .destructive) {
                                            Task { await removeFromCustomList(list: list, item: item) }
                                        } label: {
                                            Label("Quitar de la lista", systemImage: "trash")
                                        }
                                    }
                                }
                            }
                        }
                        .scrollContentBackground(.hidden)
                    }
                }
                .background(Color.darkBackground)
                .navigationTitle(list.name)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Cerrar") { selectedList = nil }
                    }
                }
            }
            .presentationDetents([.medium, .large])
        }
    }

    /**
     * Comprueba si la lista personalizada pertenece al usuario actual y puede editarse.
     *
     * @param list Registro UserListRecord de la lista abierta.
     * @return true si el usuario actual es propietario de la lista; false si es una lista ajena importada.
     */
    private func canEditList(_ list: UserListRecord) -> Bool {
        list.userId.isEmpty || list.userId == supabase.userId
    }

    /**
     * Elimina una película o serie de "Mi Lista" (favoritos) tanto en Supabase como en el estado local de la interfaz.
     *
     * @param item Elemento MediaItem que se desea retirar de "Mi Lista".
     */
    private func removeFromMyList(_ item: MediaItem) async {
        withAnimation {
            state.savedList.removeAll { $0.matches(item) }
        }
        do {
            try await supabase.removeFavorite(mediaId: item.remoteKey, title: item.title)
        } catch {
            await state.loadAll()
        }
    }

    /**
     * Elimina una película o serie de una lista personalizada en Supabase y actualiza inmediatamente el listado mostrado.
     *
     * @param list Lista personalizada UserListRecord de la que se elimina el contenido.
     * @param item Elemento MediaItem a retirar de dicha lista.
     */
    private func removeFromCustomList(list: UserListRecord, item: MediaItem) async {
        withAnimation {
            selectedListItems.removeAll { $0.matches(item) }
        }
        do {
            try await supabase.removeMediaFromList(listId: list.id, mediaId: item.remoteKey)
            await state.loadAll()
        } catch {
            selectedListItems = (try? await supabase.getListItems(listId: list.id)) ?? selectedListItems
        }
    }
}
