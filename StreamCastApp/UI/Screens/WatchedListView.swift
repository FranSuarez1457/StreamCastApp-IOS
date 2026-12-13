import SwiftUI

struct WatchedListView: View {
    @EnvironmentObject var router: AppRouter
    @EnvironmentObject var supabase: SupabaseClient

    @State private var items: [MediaItem] = []
    @State private var selectedType = "Todo"
    @State private var isLoading = true
    @State private var itemToRemove: MediaItem? = nil

    private let columns = [GridItem(.adaptive(minimum: 110), spacing: 12)]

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

            if isLoading {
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
                        ForEach(filteredItems) { item in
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
            }
        }
        .background(Color.darkBackground)
        .navigationTitle("Vistos")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            isLoading = true
            items = (try? await supabase.getWatched()) ?? []
            isLoading = false
        }
        .alert("Quitar de vistos", isPresented: Binding(
            get: { itemToRemove != nil },
            set: { if !$0 { itemToRemove = nil } }
        )) {
            Button("Quitar", role: .destructive) {
                if let item = itemToRemove {
                    Task {
                        try? await supabase.removeWatched(mediaId: item.id)
                        items.removeAll { $0.id == item.id }
                    }
                }
            }
            Button("Cancelar", role: .cancel) {}
        }
    }
}
