import Foundation

/// Define las colecciones editoriales curadas (sagas, géneros, crimen y festividades) mostradas en Explorar.
struct ColeccionExplorar: Identifiable, Hashable {
    /**
     * Identificador único de la colección basado en su título editorial.
     *
     * @return Título de la colección.
     */
    var id: String { titulo }
    let titulo: String
    let subtitulo: String
    let etiqueta: String
    let categoria: String
    let urlImagen: String
    var idsColeccion: [Int] = []
    var idsEstudio: [Int] = []
    var idsSeriesManuales: [Int] = []
    var idsPeliculasManuales: [Int] = []
    var idsGeneros: String = ""
    var idsPalabrasClave: String = ""
    var sinGeneros: String = ""

    static let todasLasColecciones: [ColeccionExplorar] = [
        // Sagas
        ColeccionExplorar(
            titulo: "Hielo y Fuego", subtitulo: "PONIENTE Y DRAGONES", etiqueta: "SAGA", categoria: "Sagas",
            urlImagen: "https://image.tmdb.org/t/p/w780/zZqpAXxVSBtxV9qPBcscfXBcL2w.jpg",
            idsSeriesManuales: [1399, 94997, 224372, 325709], idsPeliculasManuales: [591278, 492606]
        ),
        ColeccionExplorar(
            titulo: "Dune", subtitulo: "UNIVERSO ARRAKIS", etiqueta: "SAGA", categoria: "Sagas",
            urlImagen: "https://image.tmdb.org/t/p/w780/qVgZu5BTx6pu4owCvVOm4zjTfOi.jpg",
            idsColeccion: [726871], idsSeriesManuales: [90228, 19566, 9156], idsPeliculasManuales: [841, 191720]
        ),
        ColeccionExplorar(
            titulo: "Marvel", subtitulo: "UNIVERSO CINEMATOGRÁFICO", etiqueta: "SAGA", categoria: "Sagas",
            urlImagen: "https://image.tmdb.org/t/p/w780/7RyHsO4yDXtBv1zUU3mTpHeQ0d5.jpg",
            idsEstudio: [420],
            idsSeriesManuales: [118924, 114695, 84958, 85271, 88396, 88329, 92749, 91363, 138502, 202555, 138501, 122226, 114472, 92782, 92783, 61889, 38472, 62126, 62127, 62285, 67178, 1403, 61550],
            idsPeliculasManuales: [1771, 315635, 429617, 634649, 927833, 774752]
        ),
        ColeccionExplorar(
            titulo: "Star Wars", subtitulo: "SAGA SKYWALKER Y GALAXIA", etiqueta: "SAGA", categoria: "Sagas",
            urlImagen: "https://image.tmdb.org/t/p/w780/zqkmTXzjkAgXmEWLRsY4UpTWCeo.jpg",
            idsColeccion: [10],
            idsSeriesManuales: [82856, 114461, 83867, 92830, 115036, 202879, 105971, 4194, 60554, 101978, 198109, 201285],
            idsPeliculasManuales: [330459, 348350, 12180, 76180]
        ),
        ColeccionExplorar(
            titulo: "Harry Potter", subtitulo: "MUNDO MÁGICO", etiqueta: "SAGA", categoria: "Sagas",
            urlImagen: "https://image.tmdb.org/t/p/w780/bfh9Z3Ghz4FOJAfLOAhmc3ccnHU.jpg",
            idsColeccion: [1241, 435259], idsSeriesManuales: [224377], idsPeliculasManuales: [899082, 482408]
        ),
        ColeccionExplorar(
            titulo: "El Señor de los Anillos", subtitulo: "TIERRA MEDIA", etiqueta: "SAGA", categoria: "Sagas",
            urlImagen: "https://image.tmdb.org/t/p/w780/ctiw6FZK4N36LmkjSklWEbuvlq9.jpg",
            idsColeccion: [119, 121938], idsSeriesManuales: [84773], idsPeliculasManuales: [839033, 123, 453779]
        ),
        ColeccionExplorar(
            titulo: "Jurassic Park", subtitulo: "ERA DE DINOSAURIOS", etiqueta: "SAGA", categoria: "Sagas",
            urlImagen: "https://image.tmdb.org/t/p/w780/4SyDTF02R5BepqSdQmOaNCHObzF.jpg",
            idsColeccion: [328], idsSeriesManuales: [93741, 237512], idsPeliculasManuales: [150354]
        ),
        ColeccionExplorar(
            titulo: "Piratas del Caribe", subtitulo: "AVENTURAS EN ALTA MAR", etiqueta: "SAGA", categoria: "Sagas",
            urlImagen: "https://image.tmdb.org/t/p/w780/uRNgkJSkNBFbbn9fPsEjDIy8Sh3.jpg",
            idsColeccion: [295]
        ),
        ColeccionExplorar(
            titulo: "Acción Non-Stop", subtitulo: "WICK & IMPOSIBLE", etiqueta: "SAGA", categoria: "Sagas",
            urlImagen: "https://image.tmdb.org/t/p/w780/7I6VUdPj6tQECNHdviJkUHD2u89.jpg",
            idsColeccion: [404609, 87359], idsSeriesManuales: [72710]
        ),
        ColeccionExplorar(
            titulo: "James Bond 007", subtitulo: "LICENCIA PARA MATAR", etiqueta: "SAGA", categoria: "Sagas",
            urlImagen: "https://image.tmdb.org/t/p/w780/wkA622CCN2X0uwpgqYEOnUYEDf5.jpg",
            idsColeccion: [645], idsPeliculasManuales: [863319, 135921]
        ),
        ColeccionExplorar(
            titulo: "Juegos del Hambre", subtitulo: "DISTOPÍA & REBELIÓN", etiqueta: "SAGA", categoria: "Sagas",
            urlImagen: "https://image.tmdb.org/t/p/w780/eVYChqJavS1DCXFeJE2lzVUMLKp.jpg",
            idsColeccion: [131635], idsPeliculasManuales: [76479]
        ),
        ColeccionExplorar(
            titulo: "Fast & Furious", subtitulo: "A TODO GAS", etiqueta: "SAGA", categoria: "Sagas",
            urlImagen: "https://image.tmdb.org/t/p/w780/4XM8DUTQb3lhLemJC51Jx4a2EuA.jpg",
            idsColeccion: [9485], idsSeriesManuales: [95594], idsPeliculasManuales: [384018]
        ),
        ColeccionExplorar(
            titulo: "Universo DC", subtitulo: "SUPERHÉROES", etiqueta: "SAGA", categoria: "Sagas",
            urlImagen: "https://image.tmdb.org/t/p/w780/cfT29Im5VDvjE0RpyKOSdCKZal7.jpg",
            idsColeccion: [263], idsSeriesManuales: [87739, 110492, 229516]
        ),
        ColeccionExplorar(
            titulo: "Godzilla & Kong", subtitulo: "MONSTERVERSE Y TITANES", etiqueta: "SAGA", categoria: "Sagas",
            urlImagen: "https://image.tmdb.org/t/p/w780/gvLG3Fnznkxl4SmYfcK8gUuqxM8.jpg",
            idsColeccion: [535313], idsSeriesManuales: [157202, 203857]
        ),
        // Crimen & Misterio
        ColeccionExplorar(
            titulo: "True Crime", subtitulo: "CASOS REALES", etiqueta: "CRIMEN", categoria: "Crimen & Misterio",
            urlImagen: "https://image.tmdb.org/t/p/w780/5vUux2vNUTqwCzb7tVcH18XnsF.jpg",
            idsGeneros: "80,99", idsPalabrasClave: "10714"
        ),
        ColeccionExplorar(
            titulo: "Thrillers Psicológicos", subtitulo: "GIROS INESPERADOS", etiqueta: "SUSPENSE", categoria: "Crimen & Misterio",
            urlImagen: "https://image.tmdb.org/t/p/w780/lavdyiJWciCJvyLG37ZOs6HJijg.jpg",
            idsGeneros: "53,9648"
        ),
        ColeccionExplorar(
            titulo: "Mafia & Crimen", subtitulo: "EL PADRINO Y GÁNGSTERS", etiqueta: "CLÁSICO", categoria: "Crimen & Misterio",
            urlImagen: "https://image.tmdb.org/t/p/w780/ejdD20cdHNFAYAN2DlqPToXKyzx.jpg",
            idsColeccion: [230], idsPalabrasClave: "10085"
        ),
        ColeccionExplorar(
            titulo: "Zombis & Apocalipsis", subtitulo: "FIN DEL MUNDO", etiqueta: "TERROR", categoria: "Crimen & Misterio",
            urlImagen: "https://image.tmdb.org/t/p/w780/lY2DhbA7Hy44fAKddr06UrXWWaQ.jpg",
            idsPalabrasClave: "12377"
        ),
        // Géneros
        ColeccionExplorar(
            titulo: "Animación & Familia", subtitulo: "CLÁSICOS Y PIXAR", etiqueta: "ANIMACIÓN", categoria: "Géneros",
            urlImagen: "https://image.tmdb.org/t/p/w780/g7CHF8gTLGooTbP4GznIGwaqAGL.jpg",
            idsGeneros: "16,10751"
        ),
        ColeccionExplorar(
            titulo: "Anime & Manga", subtitulo: "ANIMACIÓN JAPONESA", etiqueta: "ANIME", categoria: "Géneros",
            urlImagen: "https://image.tmdb.org/t/p/w780/m4TUa2ciEWSlk37rOsjiSIvZDXE.jpg",
            idsGeneros: "16", idsPalabrasClave: "210024"
        ),
        ColeccionExplorar(
            titulo: "Comedia", subtitulo: "RISAS ASEGURADAS", etiqueta: "COMEDIA", categoria: "Géneros",
            urlImagen: "https://image.tmdb.org/t/p/w780/iuRVt8tFiXDPGgzavhuSa3QHRxD.jpg",
            idsGeneros: "35"
        ),
        ColeccionExplorar(
            titulo: "Romance & Pasión", subtitulo: "HISTORIAS DE AMOR", etiqueta: "ROMANCE", categoria: "Géneros",
            urlImagen: "https://image.tmdb.org/t/p/w780/sCzcYW9h55WcesOqA12cgEr9Exw.jpg",
            idsGeneros: "10749"
        ),
        ColeccionExplorar(
            titulo: "Ciencia Ficción", subtitulo: "VIAJES EN EL ESPACIO", etiqueta: "SCI-FI", categoria: "Géneros",
            urlImagen: "https://image.tmdb.org/t/p/w780/8sNiAPPYU14PUepFNeSNGUTiHW.jpg",
            idsGeneros: "878"
        ),
        ColeccionExplorar(
            titulo: "Documentales", subtitulo: "DESCUBRIR EL MUNDO", etiqueta: "DOCUMENTAL", categoria: "Géneros",
            urlImagen: "https://image.tmdb.org/t/p/w780/5rnvqnooLuFUUIzeYSfkCdiyXQa.jpg",
            idsGeneros: "99"
        ),
        // Festividades
        ColeccionExplorar(
            titulo: "Terror & Halloween", subtitulo: "NOCHE DE MIEDO", etiqueta: "FESTIVIDAD", categoria: "Festividades",
            urlImagen: "https://image.tmdb.org/t/p/w780/ecKQlAEG95k62SMGhvX83oEqANK.jpg",
            idsGeneros: "27"
        ),
        ColeccionExplorar(
            titulo: "Especiales Navidad", subtitulo: "FESTIVIDADES", etiqueta: "FESTIVIDAD", categoria: "Festividades",
            urlImagen: "https://image.tmdb.org/t/p/w780/ih2xVgeMS8R5WUetYE8Mr9hVTlB.jpg",
            idsPalabrasClave: "207317|9916|260365|193048|196450|255088|5570|272288", sinGeneros: "27"
        )
    ]
}

/// Reglas de negocio de filtrado y categorías disponibles para búsqueda y catálogo general.
enum ReglasBusquedaCatalogo {
    static let categoriasExplorar = ["Todos", "Sagas", "Géneros", "Crimen & Misterio", "Festividades"]
    static let filtrosTipo = ["Todo", "Películas", "Series"]
    static let opcionesOrden = ["Populares", "Mejor valoradas", "Más recientes", "A - Z"]
    static let opcionesPlataforma = ["Todas", "Netflix", "Max (HBO)", "Disney+", "Prime Video", "Apple TV+", "SkyShowtime", "Movistar+", "Filmin"]
    static let opcionesFestividad = ["Todas", "Navidad", "Halloween", "San Valentín", "Verano"]
    static let generosPeliculas = ["Todos los géneros", "Acción", "Aventura", "Animación", "Ciencia Ficción", "Comedia", "Crimen", "Documental", "Drama", "Familia", "Fantasía", "Misterio", "Romance", "Terror", "Suspense", "Bélica", "Western"]
    static let generosSeries = ["Todos los géneros", "Acción y Aventura", "Animación", "Ciencia Ficción y Fantasía", "Comedia", "Crimen", "Documental", "Drama", "Familia", "Misterio", "Telenovela", "Western"]

    /**
     * Devuelve la lista de géneros válidos en español según si el catálogo corresponde a películas o a series.
     *
     * @param esPelicula true para catálogo de películas; false para catálogo de series.
     * @return Arreglo de nombres de género con "Todos los géneros" al inicio.
     */
    static func opcionesGenero(esPelicula: Bool) -> [String] {
        esPelicula ? generosPeliculas : generosSeries
    }

    /**
     * Filtra una lista de resultados multimedia según el filtro de tipo seleccionado ("Todo", "Películas" o "Series").
     *
     * @param elementos Arreglo original de ElementoMedia.
     * @param tipoFiltro Filtro elegido por el usuario.
     * @return Arreglo filtrado de ElementoMedia.
     */
    static func filtrarPorTipo(_ elementos: [ElementoMedia], tipoFiltro: String) -> [ElementoMedia] {
        switch tipoFiltro {
        case "Películas": return elementos.filter { $0.esPelicula }
        case "Series": return elementos.filter { $0.esSerie }
        default: return elementos
        }
    }
}
