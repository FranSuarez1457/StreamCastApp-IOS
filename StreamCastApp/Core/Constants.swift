import Foundation

enum Constants {
    static let tmdbApiKey = "3597361ff266a930fb6fbed4040b57c0"
    static let tmdbBaseURL = "https://api.themoviedb.org/3"
    static let tmdbImageBaseURL = "https://image.tmdb.org/t/p/w500"
    static let tmdbBackdropBaseURL = "https://image.tmdb.org/t/p/w780"

    static let supabaseURL = "https://aiooidvcynelkvnhcsma.supabase.co"
    static let supabaseAnonKey = "sb_publishable_T3c6ESgj52lfxAWElcOvtg_J-KoFPgL"

    static let maxActiveDownloads = 15
    static let minRequiredFreeBytes: Int64 = 1_500_000_000 // 1.5 GB
}
