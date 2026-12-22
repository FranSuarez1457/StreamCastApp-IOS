import Foundation

/// Metadatos ampliados de una película obtenidos desde TMDB.
struct DetallesPelicula {
    let idTmdb: Int
    let titulo: String
    let sinopsis: String
    let generos: String
    let anio: String
    let duracionMinutos: Int
    let valoracion: String
}

/// Metadatos ampliados de una serie de televisión obtenidos desde TMDB.
struct DetallesSerie {
    let titulo: String
    let sinopsis: String
    let generos: String
    let anio: String
    let cantidadTemporadas: Int
    let titulosTemporadas: [String]
}
