import SwiftUI

struct PlatformCatalogView: View {
    let platform: Platform
    @EnvironmentObject var router: AppRouter

    @State private var selectedType = "Todo"
    @State private var selectedGenre = "Todos los géneros"
    @State private var items: [MediaItem] = []
    @State private var page = 1
    @State private var isLoading = false
    @State private var isLastPage = false

    private let columns = [GridItem(.adaptive(minimum: 110), spacing: 12)]
    private let genres = [
        "Todos los géneros", "Acción", "Aventura", "Animación", "Comedia",
        "Crimen", "Documental", "Drama", "Familia", "Fantasía", "Misterio", "Terror"
    ]

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Picker("Tipo", selection: $selectedType) {
                    ForEach(["Todo", "Películas", "Series"], id: \.self) { Text($0) }
                }
                .pickerStyle(.segmented)
                .onChange(of: selectedType) { _ in
                    Task { await load(reset: true) }
                }

                Menu {
                    ForEach(genres, id: \.self) { genre in
                        Button(genre) {
                            selectedGenre = genre
                            Task { await load(reset: true) }
                        }
                    }
                } label: {
                    Image(systemName: "tag")
                        .padding(8)
                        .amethystCard(cornerRadius: 8)
                }
            }
            .padding(.horizontal, 16)

            ScrollView {
                LazyVGrid(columns: columns, spacing: 16) {
                    ForEach(items, id: \.uniqueIdentityKey) { item in
                        MediaPosterItem(item: item, width: 110) {
                            router.navigate(to: .mediaDetail(item))
                        }
                        .onAppear {
                            if item.uniqueIdentityKey == items.last?.uniqueIdentityKey {
                                Task { await load(reset: false) }
                            }
                        }
                    }
                }
                .padding(16)

                if isLoading {
                    ProgressView().tint(.primaryAccentBright).padding()
                }
            }
        }
        .background(Color.darkBackground)
        .navigationTitle(platform.name)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if items.isEmpty {
                await load(reset: true)
            }
        }
    }

    /**
     * Carga una página del catálogo de la plataforma OTT aplicando el filtro de tipo y género seleccionados.
     *
     * @param reset Si es true reinicia la lista y vuelve a la página 1.
     */
    private func load(reset: Bool) async {
        if reset {
            page = 1
            isLastPage = false
            items = []
        }
        guard !isLoading && !isLastPage else { return }
        isLoading = true
        if let fetched = try? await TmdbClient.shared.getFilteredCatalog(
            providerId: platform.providerId,
            typeFilter: selectedType,
            genreName: selectedGenre,
            page: page
        ) {
            if fetched.isEmpty {
                isLastPage = true
            } else {
                let ids = Set(items.map(\.uniqueIdentityKey))
                items.append(contentsOf: fetched.filter { !ids.contains($0.uniqueIdentityKey) })
                page += 1
            }
        }
        isLoading = false
    }
}
