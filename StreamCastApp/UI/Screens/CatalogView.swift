import SwiftUI

struct CatalogView: View {
    @EnvironmentObject var router: AppRouter
    @ObservedObject var state: CatalogStateHolder
    @State private var showFilters = false

    private let columns = [GridItem(.adaptive(minimum: 110), spacing: 12)]

    /**
     * Calcula cuántos filtros de catálogo están modificados respecto a sus valores por defecto para mostrar el badge en el botón flotante.
     *
     * @return Número entero de filtros activos (de 0 a 4).
     */
    private var activeFilterCount: Int {
        var count = 0
        if state.selectedSort != state.sortOptions[0] { count += 1 }
        if state.selectedGenre != state.genreOptions[0] { count += 1 }
        if state.selectedPlatform != state.platformOptions[0] { count += 1 }
        if state.selectedHoliday != state.holidayOptions[0] { count += 1 }
        return count
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Group {
                if let error = state.errorMessage, state.mediaList.isEmpty {
                    OfflineStateView(message: error) {
                        Task { await state.load(reset: true) }
                    }
                } else {
                    ScrollView {
                        LazyVGrid(columns: columns, spacing: 16) {
                            ForEach(state.mediaList, id: \.uniqueIdentityKey) { item in
                                MediaPosterItem(item: item, width: 110) {
                                    router.navigate(to: .mediaDetail(item))
                                }
                                .onAppear {
                                    if item.uniqueIdentityKey == state.mediaList.last?.uniqueIdentityKey {
                                        Task { await state.load(reset: false) }
                                    }
                                }
                            }
                        }
                        .padding(16)
                        .padding(.bottom, 80)

                        if state.isLoading {
                            ProgressView()
                                .tint(.primaryAccentBright)
                                .padding()
                        }
                    }
                    .background(Color.darkBackground)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            // Botón flotante redondo de filtros superpuesto al contenido
            Button {
                showFilters = true
            } label: {
                ZStack(alignment: .topTrailing) {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Color.primaryAccent, Color.primaryAccentBright],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 58, height: 58)
                        .overlay(
                            Image(systemName: "line.3.horizontal.decrease")
                                .font(.system(size: 22, weight: .bold))
                                .foregroundStyle(.white)
                        )
                        .overlay(
                            Circle()
                                .stroke(Color.white.opacity(0.22), lineWidth: 1.2)
                        )
                        .shadow(color: Color.primaryAccent.opacity(0.5), radius: 12, x: 0, y: 6)

                    if activeFilterCount > 0 {
                        Text("\(activeFilterCount)")
                            .font(.caption2.bold())
                            .foregroundStyle(.white)
                            .frame(width: 21, height: 21)
                            .background(Color.secondaryAccent)
                            .clipShape(Circle())
                            .overlay(Circle().stroke(Color.darkBackground, lineWidth: 2))
                            .offset(x: 2, y: -2)
                    }
                }
                .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Filtros")
            .padding(.trailing, 20)
            .padding(.bottom, 22)
        }
        .background(Color.darkBackground)
        .navigationTitle(state.isMovie ? "Películas" : "Series")
        .navigationBarTitleDisplayMode(.inline)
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
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancelar") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Aplicar") {
                        dismiss()
                        onApply()
                    }
                    .bold()
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
