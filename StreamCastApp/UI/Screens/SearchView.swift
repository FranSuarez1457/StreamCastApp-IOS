import SwiftUI

struct SearchView: View {
    @EnvironmentObject var router: AppRouter
    @StateObject private var state = SearchState.shared
    @State private var searchTask: Task<Void, Never>? = nil

    private let columns = [
        GridItem(.adaptive(minimum: 110), spacing: 12)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Barra de búsqueda
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(Color.textSecondary)
                    TextField("Buscar películas, series...", text: $state.query)
                        .foregroundStyle(Color.textPrimary)
                        .autocorrectionDisabled()
                        .onChange(of: state.query) { newValue in
                            searchTask?.cancel()
                            if newValue.trimmingCharacters(in: .whitespaces).isEmpty {
                                if state.activeCollectionTitle == nil {
                                    state.results = []
                                }
                            } else {
                                state.activeCollectionTitle = nil
                                searchTask = Task {
                                    try? await Task.sleep(nanoseconds: 350_000_000)
                                    if !Task.isCancelled {
                                        await state.performSearch(reset: true)
                                    }
                                }
                            }
                        }
                    if !state.query.isEmpty || state.activeCollectionTitle != nil {
                        Button {
                            state.query = ""
                            state.activeCollectionTitle = nil
                            state.results = []
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(Color.textSecondary)
                        }
                    }
                }
                .padding(12)
                .amethystCard(cornerRadius: 12)
                .padding(.horizontal, 16)

                if state.query.isEmpty && state.activeCollectionTitle == nil {
                    // Plataformas
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Plataformas")
                            .font(.headline.bold())
                            .foregroundStyle(Color.textPrimary)
                            .padding(.horizontal, 16)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(Platform.allPlatforms) { platform in
                                    PlatformItemView(platform: platform) {
                                        router.navigate(to: .platformCatalog(platform: platform))
                                    }
                                }
                            }
                            .padding(.horizontal, 16)
                        }
                    }

                    // Categorías de colecciones
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(state.categories, id: \.self) { cat in
                                Button {
                                    state.selectedCategory = cat
                                } label: {
                                    Text(cat)
                                        .font(.caption.bold())
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 7)
                                        .background(state.selectedCategory == cat ? Color.primaryAccent : Color.darkCard)
                                        .foregroundStyle(.white)
                                        .clipShape(Capsule())
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                    }

                    // Grid de colecciones
                    let visibleCollections = state.collections.filter {
                        state.selectedCategory == "Todos" || $0.category == state.selectedCategory
                    }
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        ForEach(visibleCollections, id: \.title) { col in
                            Button {
                                state.activeCollectionTitle = col.title
                                Task { await state.performSearch(reset: true) }
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(col.title)
                                        .font(.subheadline.bold())
                                        .foregroundStyle(Color.textPrimary)
                                    Text(col.subtitle)
                                        .font(.caption2)
                                        .foregroundStyle(Color.textSecondary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(14)
                                .amethystCard(cornerRadius: 12)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                } else {
                    // Resultados de búsqueda o colección
                    if let colTitle = state.activeCollectionTitle {
                        HStack {
                            Text(colTitle)
                                .font(.title3.bold())
                                .foregroundStyle(Color.textPrimary)
                            Spacer()
                            Button("Volver") {
                                state.activeCollectionTitle = nil
                                state.results = []
                            }
                            .font(.subheadline)
                            .foregroundStyle(Color.primaryAccentGlow)
                        }
                        .padding(.horizontal, 16)
                    }

                    HStack(spacing: 8) {
                        ForEach(["Todo", "Películas", "Series"], id: \.self) { filter in
                            Button {
                                state.selectedFilterType = filter
                            } label: {
                                Text(filter)
                                    .font(.caption.bold())
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(state.selectedFilterType == filter ? Color.primaryAccentBright : Color.darkCard)
                                    .foregroundStyle(.white)
                                    .clipShape(Capsule())
                            }
                        }
                    }
                    .padding(.horizontal, 16)

                    LazyVGrid(columns: columns, spacing: 16) {
                        ForEach(state.filteredResults) { item in
                            MediaPosterItem(item: item, width: 110) {
                                router.navigate(to: .mediaDetail(item))
                            }
                            .onAppear {
                                if item.id == state.filteredResults.last?.id {
                                    Task { await state.performSearch(reset: false) }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)

                    if state.isLoading {
                        ProgressView()
                            .tint(.primaryAccentBright)
                            .frame(maxWidth: .infinity)
                            .padding()
                    }
                }
            }
            .padding(.vertical, 12)
        }
        .background(Color.darkBackground)
        .navigationTitle("Explorar")
        .navigationBarTitleDisplayMode(.inline)
    }
}
