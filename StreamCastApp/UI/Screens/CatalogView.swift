import SwiftUI

struct CatalogView: View {
    @EnvironmentObject var router: AppRouter
    @ObservedObject var state: CatalogStateHolder
    @State private var showFilters = false

    private let columns = [GridItem(.adaptive(minimum: 110), spacing: 12)]

    var body: some View {
        Group {
            if let error = state.errorMessage, state.mediaList.isEmpty {
                OfflineStateView(message: error) {
                    Task { await state.load(reset: true) }
                }
            } else {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 16) {
                        ForEach(state.mediaList) { item in
                            MediaPosterItem(item: item, width: 110) {
                                router.navigate(to: .mediaDetail(item))
                            }
                            .onAppear {
                                if item.id == state.mediaList.last?.id {
                                    Task { await state.load(reset: false) }
                                }
                            }
                        }
                    }
                    .padding(16)

                    if state.isLoading {
                        ProgressView()
                            .tint(.primaryAccentBright)
                            .padding()
                    }
                }
                .background(Color.darkBackground)
            }
        }
        .navigationTitle(state.isMovie ? "Películas" : "Series")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showFilters = true
                } label: {
                    Image(systemName: "line.3.horizontal.decrease.circle")
                }
            }
        }
        .sheet(isPresented: $showFilters) {
            CatalogFiltersSheet(state: state) {
                Task { await state.load(reset: true) }
            }
        }
        .task {
            if state.mediaList.isEmpty {
                await state.load(reset: true)
            }
        }
    }
}

private struct CatalogFiltersSheet: View {
    @ObservedObject var state: CatalogStateHolder
    let onApply: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Picker("Ordenar por", selection: $state.selectedSort) {
                    ForEach(state.sortOptions, id: \.self) { Text($0) }
                }
                Picker("Género", selection: $state.selectedGenre) {
                    ForEach(state.genreOptions, id: \.self) { Text($0) }
                }
                Picker("Plataforma", selection: $state.selectedPlatform) {
                    ForEach(state.platformOptions, id: \.self) { Text($0) }
                }
                Picker("Festividad", selection: $state.selectedHoliday) {
                    ForEach(state.holidayOptions, id: \.self) { Text($0) }
                }

                Button("Restablecer filtros", role: .destructive) {
                    state.selectedSort = state.sortOptions[0]
                    state.selectedGenre = state.genreOptions[0]
                    state.selectedPlatform = state.platformOptions[0]
                    state.selectedHoliday = state.holidayOptions[0]
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.darkBackground)
            .navigationTitle("Filtros")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Aplicar") {
                        dismiss()
                        onApply()
                    }
                    .bold()
                }
            }
        }
        .presentationDetents([.medium])
    }
}
