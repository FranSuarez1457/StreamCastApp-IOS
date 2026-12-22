import Foundation

/// Representa un episodio individual de una serie de televisión.
struct Episodio: Identifiable, Codable, Hashable {
    var id: String
    var idSerie: String
    var numeroTemporada: Int
    var numeroEpisodio: Int
    var titulo: String
    var duracion: String?
    var urlImagen: String?
    var sinopsis: String?

    /**
     * Crea una instancia de Episodio con los metadatos de un capítulo concreto.
     *
     * @param id Identificador único del episodio.
     * @param idSerie Identificador de la serie propietaria.
     * @param numeroTemporada Número de temporada.
     * @param numeroEpisodio Número de episodio dentro de la temporada.
     * @param titulo Nombre visible del episodio.
     * @param duracion Duración formateada opcional (por ejemplo, "52 min").
     * @param urlImagen URL de la miniatura del episodio.
     * @param sinopsis Sinopsis opcional del capítulo.
     */
    init(
        id: String = UUID().uuidString,
        idSerie: String = "",
        numeroTemporada: Int = 1,
        numeroEpisodio: Int = 1,
        titulo: String = "",
        duracion: String? = nil,
        urlImagen: String? = nil,
        sinopsis: String? = nil
    ) {
        self.id = id
        self.idSerie = idSerie
        self.numeroTemporada = numeroTemporada
        self.numeroEpisodio = numeroEpisodio
        self.titulo = titulo
        self.duracion = duracion
        self.urlImagen = urlImagen
        self.sinopsis = sinopsis
    }
}
