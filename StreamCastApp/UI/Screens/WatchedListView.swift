import SwiftUI

struct WatchedListView: View {
    @EnvironmentObject var router: AppRouter
    @EnvironmentObject var supabase: SupabaseClient
    @ObservedObject private var profileState = ProfileState.shared

    @State private var items: [MediaItem] = []
    @State private var selectedType = "Todo"
    @State private var isLoading = true
    @State private var itemToRemove: MediaItem? = nil

    private let columns = [GridItem(.adaptive(minimum: 110), spacing: 12)]

    /**
     * Filtra el historial de títulos vistos según el selector segmentado ("Todo", "Películas" o "Series").
     *
     * @return Arreglo de MediaItem vistos correspondientes al tipo elegido.
     */
    private var filteredItems: [MediaItem] {
        switch selectedType {
        case "Películas": return items.filter { $0.isMovie }
        case "Series": return items.filter { $0.isSeries }
        default: return items
        }
    }

    var body: some View {
        VStack(spacing: 12) {
            Picker("Tipo", selection: $selectedType) {
                ForEach(["Todo", "Películas", "Series"], id: \.self) { Text($0) }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)

            if isLoading && items.isEmpty {
                Spacer()
                ProgressView().tint(.primaryAccentBright)
                Spacer()
            } else if filteredItems.isEmpty {
                Spacer()
                Text("No hay títulos marcados como vistos.")
                    .foregroundStyle(Color.textSecondary)
                Spacer()
            } else {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 16) {
                        ForEach(filteredItems, id: \.uniqueIdentityKey) { item in
                            MediaPosterItem(item: item, width: 110) {
                                router.navigate(to: .mediaDetail(item))
                            }
                            .contextMenu {
                                Button(role: .destructive) {
                                    itemToRemove = item
                                } label: {
                                    Label("Quitar de vistos", systemImage: "trash")
                                }
                            }
                        }
                    }
                    .padding(16)
                }
                .refreshable {
                    await reloadWatched()
                }
            }
        }
        .background(Color.darkBackground)
        .navigationTitle("Vistos")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await reloadWatched()
        }
        .onAppear {
            Task { await reloadWatched() }
        }
        .alert("Quitar de vistos", isPresented: Binding(
            get: { itemToRemove != nil },
            set: { if !$0 { itemToRemove = nil } }
        )) {
            Button("Quitar", role: .destructive) {
                if let item = itemToRemove {
                    Task { await removeWatchedItem(item) }
                }
            }
            Button("Cancelar", role: .cancel) {}
        }
    }

    /**
     * Descarga desde Supabase el historial actualizado de títulos vistos de la cuenta activa y sincroniza ProfileState.
     */
    private func reloadWatched() async {
        if items.isEmpty {
            isLoading = true
        }
        let fetched = (try? await supabase.getWatched()) ?? profileState.watchedList
        items = fetched
        profileState.watchedList = fetched
        isLoading = false
    }

    /**
     * Elimina un título del historial de vistos en Supabase y actualiza inmediatamente la vista y el contador del perfil.
     *
     * @param item Elemento MediaItem seleccionado para retirar de vistos.
     */
    private func removeWatchedItem(_ item: MediaItem) async {
        do {
            try await supabase.removeWatched(mediaId: item.remoteKey, title: item.title)
            withAnimation {
                items.removeAll { $0.matches(item) }
                profileState.watchedList.removeAll { $0.matches(item) }
            }
        } catch {
            await reloadWatched()
        }
    }
}
