import SwiftUI

struct SearchView: View {
    @EnvironmentObject var router: AppRouter
    @ObservedObject private var state = SearchState.shared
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
                                if state.activeCollection == nil {
                                    state.results = []
                                }
                            } else {
                                state.activeCollection = nil
                                searchTask = Task {
                                    try? await Task.sleep(nanoseconds: 350_000_000)
                                    if !Task.isCancelled {
                                        await state.performSearch(reset: true)
                                    }
                                }
                            }
                        }
                    if !state.query.isEmpty || state.activeCollection != nil {
                        Button {
                            state.query = ""
                            state.activeCollection = nil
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

                if state.query.isEmpty && state.activeCollection == nil {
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
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        state.selectedCategory = cat
                                    }
                                } label: {
                                    Text(cat)
                                        .font(.caption.bold())
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 8)
                                        .background(state.selectedCategory == cat ? Color.primaryAccent : Color.darkCard)
                                        .foregroundStyle(.white)
                                        .clipShape(Capsule())
                                        .contentShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                    .zIndex(2)

                    // Grid de colecciones con imagen backdrop cinemática
                    let visibleCollections = state.collections.filter {
                        state.selectedCategory == "Todos" || $0.category == state.selectedCategory
                    }
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                        ForEach(visibleCollections) { col in
                            Button {
                                state.activeCollection = col
                                Task { await state.performSearch(reset: true) }
                            } label: {
                                CollectionCardView(collection: col)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                } else {
                    // Resultados de búsqueda o colección
                    if let col = state.activeCollection {
                        HStack {
                            Text(col.title)
                                .font(.title3.bold())
                                .foregroundStyle(Color.textPrimary)
                            Spacer()
                            Button("Volver") {
                                state.activeCollection = nil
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
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    state.selectedFilterType = filter
                                }
                            } label: {
                                Text(filter)
                                    .font(.caption.bold())
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(state.selectedFilterType == filter ? Color.primaryAccentBright : Color.darkCard)
                                    .foregroundStyle(.white)
                                    .clipShape(Capsule())
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                    .zIndex(2)

                    LazyVGrid(columns: columns, spacing: 16) {
                        ForEach(state.filteredResults, id: \.uniqueIdentityKey) { item in
                            MediaPosterItem(item: item, width: 110) {
                                router.navigate(to: .mediaDetail(item))
                            }
                            .onAppear {
                                if item.uniqueIdentityKey == state.filteredResults.last?.uniqueIdentityKey {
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

private struct CollectionCardView: View {
    let collection: ExploreCollection

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Color.darkCard
                .overlay {
                    AsyncImage(url: URL(string: collection.imageUrl)) { phase in
                        switch phase {
                        case .success(let image):
                            image
                                .resizable()
                                .scaledToFill()
                        default:
                            Color.darkCard
                        }
                    }
                    .allowsHitTesting(false)
                }
                .clipped()

            LinearGradient(
                colors: [Color.black.opacity(0.25), Color.black.opacity(0.88)],
                startPoint: .top,
                endPoint: .bottom
            )
            .allowsHitTesting(false)

            VStack(alignment: .leading, spacing: 3) {
                Text(collection.tag)
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.primaryAccent.opacity(0.85))
                    .clipShape(Capsule())

                Text(collection.title)
                    .font(.subheadline.bold())
                    .foregroundStyle(.white)
                    .lineLimit(1)

                Text(collection.subtitle)
                    .font(.caption2)
                    .foregroundStyle(Color.textSecondary)
                    .lineLimit(1)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(height: 115)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
    }
}
